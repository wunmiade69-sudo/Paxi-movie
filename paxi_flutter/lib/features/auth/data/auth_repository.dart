import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/storage/paxi_secure_storage.dart';
import '../domain/auth_validation.dart';
import '../domain/paxi_profile.dart';

class DeviceLoginChallenge {
  const DeviceLoginChallenge({
    required this.requiresCode,
    this.challengeId,
    this.maskedEmail,
  });

  final bool requiresCode;
  final String? challengeId;
  final String? maskedEmail;
}

class PaxiAuthRepository {
  PaxiAuthRepository(this.client, {PaxiSecureStorage? secureStorage})
    : _secureStorage = secureStorage ?? PaxiSecureStorage();

  final SupabaseClient client;
  final PaxiSecureStorage _secureStorage;

  String get currentEmail => client.auth.currentUser?.email ?? '';
  User? get currentUser => client.auth.currentUser;

  Future<String> getDeviceId() => _secureStorage.getOrCreateDeviceId();

  Future<void> signUp({
    required String email,
    required String password,
    required String displayName,
  }) async {
    final response = await client.auth.signUp(
      email: AuthValidation.normalizeEmail(email),
      password: password,
      data: {'display_name': displayName.trim()},
    );
    if (response.user == null) {
      throw Exception(
        'PAXI could not create the account. Check your details and try again.',
      );
    }
    // Registration must remain pending until the user enters the code sent by
    // Supabase Auth. A session here means Confirm email is disabled.
    if (response.session != null) {
      await client.auth.signOut(scope: SignOutScope.local);
      throw Exception(
        'Email confirmation is not enabled for this Supabase project. '
        'Enable Confirm email in Authentication settings before allowing registrations.',
      );
    }
  }

  Future<void> resendSignupEmailCode(String email) async {
    await client.auth.resend(
      type: OtpType.signup,
      email: AuthValidation.normalizeEmail(email),
    );
  }

  Future<AuthResponse> verifySignupEmailCode({
    required String email,
    required String code,
  }) {
    return client.auth.verifyOTP(
      type: OtpType.signup,
      email: AuthValidation.normalizeEmail(email),
      token: code.trim(),
    );
  }

  Future<DeviceLoginChallenge> beginPasswordDeviceLogin({
    required String email,
    required String password,
    required String deviceId,
  }) async {
    final response = await client.functions.invoke(
      'begin-device-login',
      body: {
        'email': AuthValidation.normalizeEmail(email),
        'password': password,
        'deviceId': deviceId,
      },
    );
    final data = response.data;
    if (data is! Map) {
      throw Exception(
        'The sign-in security service returned an invalid response.',
      );
    }
    // `requiresOtp` is the deployed Edge Function's existing JSON contract.
    // Keep that wire key for backend compatibility, but use email-code wording
    // everywhere in the app-facing API and UI. Fail closed on malformed data.
    final requiresEmailCode = data['requiresOtp'];
    if (requiresEmailCode is! bool) {
      throw Exception(
        'The sign-in security service returned an incomplete response.',
      );
    }
    if (!requiresEmailCode) {
      return const DeviceLoginChallenge(requiresCode: false);
    }
    final challengeId = data['challengeId']?.toString();
    if (challengeId == null || challengeId.isEmpty) {
      throw Exception(
        'PAXI could not prepare the device verification. Try signing in again.',
      );
    }
    return DeviceLoginChallenge(
      requiresCode: true,
      challengeId: challengeId,
      maskedEmail: data['maskedEmail']?.toString(),
    );
  }

  Future<void> verifyNewDeviceCode({
    required String challengeId,
    required String code,
    required String deviceId,
  }) async {
    final response = await client.functions.invoke(
      'verify-device-login',
      body: {
        'challengeId': challengeId,
        'code': code.trim(),
        'deviceId': deviceId,
      },
    );
    final data = response.data;
    if (data is! Map || data['verified'] != true) {
      throw Exception(
        'That code is incorrect or has expired. Request a new code and try again.',
      );
    }
  }

  Future<void> signInWithPassword({
    required String email,
    required String password,
  }) async {
    final response = await client.auth.signInWithPassword(
      email: AuthValidation.normalizeEmail(email),
      password: password,
    );
    if (response.session == null) {
      throw Exception(
        'PAXI could not start a secure session. Please try again.',
      );
    }
  }

  Future<void> trustCurrentDevice(String deviceId) async {
    final response = await client.functions.invoke(
      'trust-current-device',
      body: {'deviceId': deviceId},
    );
    final data = response.data;
    if (data is! Map || data['trusted'] != true) {
      throw Exception(
        'PAXI could not securely remember this device. Sign in again.',
      );
    }
  }

  Future<void> sendPasswordResetEmail(String email) async {
    await client.auth.resetPasswordForEmail(
      AuthValidation.normalizeEmail(email),
    );
  }

  Future<AuthResponse> verifyPasswordResetEmailCode({
    required String email,
    required String code,
  }) {
    return client.auth.verifyOTP(
      type: OtpType.recovery,
      email: AuthValidation.normalizeEmail(email),
      token: code.trim(),
    );
  }

  Future<void> updatePassword(String password) async {
    await client.auth.updateUser(UserAttributes(password: password));
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await client.auth.updateUser(
      UserAttributes(password: newPassword, currentPassword: currentPassword),
    );
  }

  Future<PaxiProfile> ensureMyProfile() async {
    final raw = await client.rpc('ensure_my_profile');
    final row = raw is List && raw.isNotEmpty ? raw.first : raw;
    if (row is! Map) {
      throw Exception(
        'PAXI could not load your account profile. Please retry.',
      );
    }
    return PaxiProfile.fromJson(Map<String, dynamic>.from(row));
  }

  Future<PaxiProfile> updateMyProfile({
    required String displayName,
    String? phone,
  }) async {
    final user = client.auth.currentUser;
    if (user == null) throw Exception('Sign in again to update your profile.');
    final normalizedName = displayName.trim();
    if (normalizedName.length < 2 || normalizedName.length > 80) {
      throw Exception('Your display name must be between 2 and 80 characters.');
    }
    final normalizedPhone = phone?.trim();
    if ((normalizedPhone?.length ?? 0) > 32) {
      throw Exception('Enter a valid phone number.');
    }
    final row = await client
        .from('profiles')
        .update({
          'display_name': normalizedName,
          'phone': (normalizedPhone == null || normalizedPhone.isEmpty)
              ? null
              : normalizedPhone,
        })
        .eq('user_id', user.id)
        .select()
        .single();
    return PaxiProfile.fromJson(Map<String, dynamic>.from(row));
  }

  Future<void> signOut() => client.auth.signOut(scope: SignOutScope.local);

  Future<void> deleteAccount() async {
    final response = await client.functions.invoke(
      'delete-account',
      body: const <String, dynamic>{},
    );
    final data = response.data;
    if (data is! Map || data['success'] != true) {
      throw Exception(
        'PAXI could not complete the account deletion. Contact support.',
      );
    }
    // The Edge Function has deleted the server-side user. Clear the local
    // persisted session even if the server has already invalidated its token.
    try {
      await client.auth.signOut(scope: SignOutScope.local);
    } catch (_) {
      // Clearing secure storage is handled by the auth client on sign-out;
      // token revocation by deleteUser may make the second server call fail.
    }
  }
}

String friendlyAuthError(
  Object error, {
  String fallback = 'Something went wrong. Please try again.',
}) {
  final message = error.toString().toLowerCase();
  if (message.contains('incorrect or has expired') ||
      message.contains('invalid token') ||
      message.contains('otp_expired') ||
      message.contains('token has expired')) {
    return 'That code is incorrect or has expired. Check the newest email or request a fresh code.';
  }
  if (message.contains('invalid login credentials') ||
      message.contains('email or password is incorrect')) {
    return 'Your email or password is incorrect. Check both and try again. Confirm your email if you just registered.';
  }
  if (message.contains('email not confirmed') ||
      message.contains('email_not_confirmed')) {
    return 'Confirm your email with the code we sent before signing in.';
  }
  if (message.contains('already registered') ||
      message.contains('user already exists')) {
    return 'An account may already exist with this email. Try signing in or request a password reset.';
  }
  if (message.contains('too many') ||
      message.contains('rate limit') ||
      message.contains('429')) {
    return 'Too many attempts. Please wait a little while before requesting another email code.';
  }
  if (message.contains('smtp') || message.contains('email rate limit')) {
    return 'PAXI could not send the email right now. Please try again shortly.';
  }
  if (message.contains('weak password') ||
      message.contains('password should')) {
    return 'Choose a stronger password with at least 8 characters.';
  }
  if (message.contains('network') ||
      message.contains('socketexception') ||
      message.contains('failed host lookup')) {
    return 'A network connection is needed. Check your internet and try again.';
  }
  return fallback;
}
