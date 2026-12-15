import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_providers.dart';
import '../../../core/theme/paxi_theme.dart';
import '../../../core/widgets/paxi_components.dart';
import '../data/auth_repository.dart';
import '../domain/auth_validation.dart';

enum _AuthMode { signIn, signUp }

enum _AuthStep { credentials, signupCode, deviceCode, resetCode, resetPassword }

class AuthPage extends ConsumerStatefulWidget {
  const AuthPage({super.key});

  @override
  ConsumerState<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends ConsumerState<AuthPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _codeController = TextEditingController();

  _AuthMode _mode = _AuthMode.signIn;
  _AuthStep _step = _AuthStep.credentials;
  bool _busy = false;
  String _busyLabel = 'Please wait…';
  bool _passwordVisible = false;
  Timer? _resendTimer;
  int _resendSeconds = 0;
  String? _challengeId;
  String? _maskedEmail;
  String? _feedback;
  bool _feedbackIsError = false;

  String get _email => AuthValidation.normalizeEmail(_emailController.text);
  PaxiAuthRepository? get _repository {
    final client = ref.read(supabaseClientProvider);
    return client == null ? null : PaxiAuthRepository(client);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _resendTimer?.cancel();
    _codeController.dispose();
    super.dispose();
  }

  void _message(String message, {bool error = false}) {
    if (!mounted) return;
    setState(() {
      _feedback = message;
      _feedbackIsError = error;
    });
  }

  void _startResendCooldown() {
    _resendTimer?.cancel();
    if (!mounted) return;
    setState(() => _resendSeconds = 30);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendSeconds <= 1) {
        timer.cancel();
        setState(() => _resendSeconds = 0);
      } else {
        setState(() => _resendSeconds -= 1);
      }
    });
  }

  Future<void> _run(
    Future<void> Function(PaxiAuthRepository repository) action, {
    String busyLabel = 'Please wait…',
  }) async {
    final repository = _repository;
    if (repository == null) {
      _message(
        'PAXI account services are not configured in this build.',
        error: true,
      );
      return;
    }
    if (_busy) return;
    setState(() {
      _busy = true;
      _busyLabel = busyLabel;
      _feedback = null;
    });
    try {
      await action(repository);
    } catch (error) {
      _message(friendlyAuthError(error), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submitCredentials() async {
    if (!_formKey.currentState!.validate()) return;
    final password = _passwordController.text;
    if (_mode == _AuthMode.signUp &&
        password != _confirmPasswordController.text) {
      _message('The passwords do not match.', error: true);
      return;
    }
    await _run((repository) async {
      if (_mode == _AuthMode.signUp) {
        await repository.signUp(
          email: _email,
          password: password,
          displayName: _nameController.text,
        );
        if (!mounted) return;
        setState(() {
          _step = _AuthStep.signupCode;
          _codeController.clear();
        });
        _startResendCooldown();
        _message(
          'We sent an email verification code to $_email. Enter the code from your inbox to activate your account.',
        );
        return;
      }

      final deviceId = await repository.getDeviceId();
      final challenge = await repository.beginPasswordDeviceLogin(
        email: _email,
        password: password,
        deviceId: deviceId,
      );
      if (challenge.requiresCode) {
        if (!mounted) return;
        setState(() {
          _challengeId = challenge.challengeId;
          _maskedEmail = challenge.maskedEmail ?? _email;
          _step = _AuthStep.deviceCode;
          _codeController.clear();
        });
        _startResendCooldown();
        _message(
          'A new-device verification code has been sent to ${_maskedEmail!}. It expires in 10 minutes.',
        );
        return;
      }
      // The live begin-device-login function updates last_seen_at for a
      // previously trusted installation before indicating that no new code is needed.
      await repository.signInWithPassword(email: _email, password: password);
      await repository.ensureMyProfile();
    }, busyLabel: _mode == _AuthMode.signUp
        ? 'Creating your account…'
        : 'Securing your sign-in…');
  }

  Future<void> _verifyEmailCode() async {
    final code = _codeController.text.trim();
    final isDeviceCode = _step == _AuthStep.deviceCode;
    final isValid = isDeviceCode
        ? AuthValidation.isValidDeviceCode(code)
        : AuthValidation.isValidEmailCode(code);
    if (!isValid) {
      _message(
        isDeviceCode
            ? 'Enter the six-digit new-device verification code.'
            : 'Enter the complete email code. Use every digit shown in the email.',
        error: true,
      );
      return;
    }

    await _run((repository) async {
      if (_step == _AuthStep.signupCode) {
        final response = await repository.verifySignupEmailCode(
          email: _email,
          code: code,
        );
        if (response.session == null) {
          throw Exception(
            'The email code was accepted, but PAXI did not receive a session. Try signing in.',
          );
        }
        await repository.ensureMyProfile();
        // Signup verification already proves control of the email. Trust the
        // installation when the backend permits immediate post-signup trust.
        try {
          final deviceId = await repository.getDeviceId();
          await repository.trustCurrentDevice(deviceId);
        } catch (_) {
          // Older pending registrations may exceed the backend's immediate
          // signup-trust window. The next password login performs the device check.
        }
        return;
      }

      if (_step == _AuthStep.deviceCode) {
        final challengeId = _challengeId;
        if (challengeId == null) {
          throw Exception(
            'This device check has expired. Request a fresh code.',
          );
        }
        final deviceId = await repository.getDeviceId();
        await repository.verifyNewDeviceCode(
          challengeId: challengeId,
          code: code,
          deviceId: deviceId,
        );
        await repository.signInWithPassword(
          email: _email,
          password: _passwordController.text,
        );
        // The live consume_paxi_device_login_challenge RPC has already
        // atomically consumed the code and trusted this installation.
        await repository.ensureMyProfile();
        return;
      }

      if (_step == _AuthStep.resetCode) {
        final response = await repository.verifyPasswordResetEmailCode(
          email: _email,
          code: code,
        );
        if (response.session == null) {
          throw Exception(
            'The reset code was accepted, but the recovery session could not be created. Request a new email code.',
          );
        }
        if (!mounted) return;
        setState(() {
          _step = _AuthStep.resetPassword;
          _passwordController.clear();
          _confirmPasswordController.clear();
        });
        _message(
          'Email address confirmed. Choose a new password for your PAXI account.',
        );
      }
    }, busyLabel: 'Verifying your code…');
  }

  Future<void> _requestPasswordReset() async {
    if (!AuthValidation.isValidEmail(_email)) {
      _message('Enter your account email address first.', error: true);
      return;
    }
    await _run((repository) async {
      await repository.sendPasswordResetEmail(_email);
      if (!mounted) return;
      setState(() {
        _step = _AuthStep.resetCode;
        _codeController.clear();
      });
      _startResendCooldown();
      _message(
        'We sent a password recovery code to $_email. Enter the code from your email.',
      );
    }, busyLabel: 'Preparing account recovery…');
  }

  Future<void> _resendCode() async {
    if (_resendSeconds > 0 || _busy) return;
    await _run((repository) async {
      if (_step == _AuthStep.signupCode) {
        await repository.resendSignupEmailCode(_email);
        _codeController.clear();
        _startResendCooldown();
        _message(
          'A new email verification code has been sent. Use the newest email.',
        );
        return;
      }
      if (_step == _AuthStep.resetCode) {
        await repository.sendPasswordResetEmail(_email);
        _codeController.clear();
        _startResendCooldown();
        _message(
          'A new password recovery code has been sent. Use the newest email.',
        );
        return;
      }
      if (_step == _AuthStep.deviceCode) {
        final challenge = await repository.beginPasswordDeviceLogin(
          email: _email,
          password: _passwordController.text,
          deviceId: await repository.getDeviceId(),
        );
        if (!challenge.requiresCode || challenge.challengeId == null) {
          await repository.signInWithPassword(
            email: _email,
            password: _passwordController.text,
          );
          await repository.ensureMyProfile();
          return;
        }
        if (!mounted) return;
        setState(() {
          _challengeId = challenge.challengeId;
          _maskedEmail = challenge.maskedEmail ?? _email;
          _codeController.clear();
        });
        _startResendCooldown();
        _message(
          'A fresh new-device verification code has been sent. The earlier code is no longer valid.',
        );
      }
    }, busyLabel: 'Sending a new code…');
  }

  Future<void> _saveNewPassword() async {
    if (!AuthValidation.isValidPassword(_passwordController.text)) {
      _message('Use a password with at least 8 characters.', error: true);
      return;
    }
    if (_passwordController.text != _confirmPasswordController.text) {
      _message('The passwords do not match.', error: true);
      return;
    }
    await _run((repository) async {
      await repository.updatePassword(_passwordController.text);
      await repository.signOut();
      if (!mounted) return;
      setState(() {
        _mode = _AuthMode.signIn;
        _step = _AuthStep.credentials;
        _passwordController.clear();
        _confirmPasswordController.clear();
        _codeController.clear();
      });
      _message(
        'Your password has been updated. Sign in with your new password.',
      );
    }, busyLabel: 'Updating your password…');
  }

  void _switchMode(_AuthMode mode) {
    _resendTimer?.cancel();
    _resendTimer = null;
    setState(() {
      _resendSeconds = 0;
      _mode = mode;
      _step = _AuthStep.credentials;
      _feedback = null;
      _challengeId = null;
      _codeController.clear();
      _passwordController.clear();
      _confirmPasswordController.clear();
    });
  }

  void _backToSignIn() {
    _resendTimer?.cancel();
    _resendTimer = null;
    setState(() {
      _resendSeconds = 0;
      _mode = _AuthMode.signIn;
      _step = _AuthStep.credentials;
      _feedback = null;
      _challengeId = null;
      _codeController.clear();
      _passwordController.clear();
      _confirmPasswordController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final startupError = ref.watch(startupErrorProvider);
    final configured = ref.watch(appConfigProvider).isSupabaseConfigured;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 28, 22, 36),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildBrand(),
                  const SizedBox(height: 30),
                  Text(
                    _heading,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _subheading,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: PaxiColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 22),
                  if (!configured || startupError != null) ...[
                    PaxiSurface(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.cloud_off_outlined,
                            color: PaxiColors.warning,
                            size: 28,
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Account service unavailable',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            startupError ??
                                'This build is missing the PAXI Supabase URL or publishable key.',
                            style: const TextStyle(
                              color: PaxiColors.textSecondary,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    if (_feedback != null) _buildFeedback(),
                    const SizedBox(height: 14),
                    _buildCurrentStep(),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String get _heading {
    switch (_step) {
      case _AuthStep.credentials:
        return _mode == _AuthMode.signUp
            ? 'Create your account'
            : 'Welcome back';
      case _AuthStep.signupCode:
        return 'Verify your email';
      case _AuthStep.deviceCode:
        return 'Confirm this device';
      case _AuthStep.resetCode:
        return 'Recover your account';
      case _AuthStep.resetPassword:
        return 'Choose a new password';
    }
  }

  String get _subheading {
    switch (_step) {
      case _AuthStep.credentials:
        return _mode == _AuthMode.signUp
            ? 'Create your PAXI Movie account. We will email you a verification code.'
            : 'Sign in with your email and password. A new device may need a verification code.';
      case _AuthStep.signupCode:
        return 'Enter the email verification code sent to $_email to activate your account.';
      case _AuthStep.deviceCode:
        return 'Enter the six-digit code sent to ${_maskedEmail ?? 'your email'} to finish signing in.';
      case _AuthStep.resetCode:
        return 'Enter the recovery code sent to $_email. Include every digit in the message.';
      case _AuthStep.resetPassword:
        return 'Your recovery code is confirmed. Set a new password for your account.';
    }
  }

  Widget _buildBrand() {
    return Row(
      children: [
        Container(
          height: 54,
          width: 54,
          decoration: BoxDecoration(
            color: PaxiColors.gold,
            borderRadius: BorderRadius.circular(17),
          ),
          child: const Icon(
            Icons.play_arrow_rounded,
            color: Color(0xFF15120A),
            size: 34,
          ),
        ),
        const SizedBox(width: 14),
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'PAXI MOVIE',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.5,
              ),
            ),
            SizedBox(height: 3),
            Text(
              'YOUR ENTERTAINMENT ACCOUNT',
              style: TextStyle(
                color: PaxiColors.goldOnDark,
                fontSize: 9,
                letterSpacing: 1.25,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildFeedback() {
    final color = _feedbackIsError ? PaxiColors.error : PaxiColors.goldOnDark;
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            _feedbackIsError
                ? Icons.error_outline
                : Icons.mark_email_read_outlined,
            color: color,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(_feedback!, style: const TextStyle(height: 1.45)),
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentStep() {
    if (_step == _AuthStep.signupCode ||
        _step == _AuthStep.deviceCode ||
        _step == _AuthStep.resetCode) {
      return _buildCodeEntry();
    }
    if (_step == _AuthStep.resetPassword) return _buildResetPassword();
    return _buildCredentials();
  }

  Widget _buildCredentials() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_mode == _AuthMode.signUp) ...[
            _fieldLabel('Display name'),
            TextFormField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              maxLength: 80,
              decoration: const InputDecoration(
                hintText: 'How should we address you?',
                counterText: '',
              ),
              validator: (value) =>
                  AuthValidation.isValidDisplayName(value ?? '')
                  ? null
                  : 'Enter a display name between 2 and 80 characters.',
            ),
            const SizedBox(height: 15),
          ],
          _fieldLabel('Email address'),
          TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            textInputAction: TextInputAction.next,
            autocorrect: false,
            decoration: const InputDecoration(
              hintText: 'name@example.com',
              prefixIcon: Icon(Icons.email_outlined),
            ),
            validator: (value) => AuthValidation.isValidEmail(value ?? '')
                ? null
                : 'Enter a valid email address.',
          ),
          const SizedBox(height: 15),
          _fieldLabel('Password'),
          TextFormField(
            controller: _passwordController,
            obscureText: !_passwordVisible,
            autofillHints: _mode == _AuthMode.signUp
                ? const [AutofillHints.newPassword]
                : const [AutofillHints.password],
            textInputAction: _mode == _AuthMode.signUp
                ? TextInputAction.next
                : TextInputAction.done,
            decoration: InputDecoration(
              hintText: 'At least 8 characters',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                onPressed: () =>
                    setState(() => _passwordVisible = !_passwordVisible),
                icon: Icon(
                  _passwordVisible
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
              ),
            ),
            validator: (value) => AuthValidation.isValidPassword(value ?? '')
                ? null
                : 'Use at least 8 characters.',
            onFieldSubmitted: (_) =>
                _mode == _AuthMode.signIn ? _submitCredentials() : null,
          ),
          if (_mode == _AuthMode.signUp) ...[
            const SizedBox(height: 15),
            _fieldLabel('Confirm password'),
            TextFormField(
              controller: _confirmPasswordController,
              obscureText: !_passwordVisible,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                hintText: 'Enter your password again',
              ),
              validator: (value) => value == _passwordController.text
                  ? null
                  : 'The passwords do not match.',
              onFieldSubmitted: (_) => _submitCredentials(),
            ),
          ],
          if (_mode == _AuthMode.signIn)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _busy ? null : _requestPasswordReset,
                child: const Text('Forgot password?'),
              ),
            )
          else
            const Padding(
              padding: EdgeInsets.only(top: 13),
              child: Text(
                'A verification code will be sent to your email before the account is activated.',
                style: TextStyle(
                  color: PaxiColors.textSecondary,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
            ),
          const SizedBox(height: 16),
          _primaryButton(
            _mode == _AuthMode.signUp ? 'Create account' : 'Sign in',
            _submitCredentials,
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                _mode == _AuthMode.signUp
                    ? 'Already have an account?'
                    : 'New to PAXI Movie?',
                style: const TextStyle(color: PaxiColors.textSecondary),
              ),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => _switchMode(
                        _mode == _AuthMode.signUp
                            ? _AuthMode.signIn
                            : _AuthMode.signUp,
                      ),
                child: Text(
                  _mode == _AuthMode.signUp ? 'Sign in' : 'Create account',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCodeEntry() {
    final deviceCode = _step == _AuthStep.deviceCode;
    final label = deviceCode
        ? 'Six-digit sign-in code'
        : _step == _AuthStep.signupCode
        ? 'Email verification code'
        : 'Password recovery code';
    final maxLength = deviceCode ? 6 : 10;
    final recipient = deviceCode ? (_maskedEmail ?? _email) : _email;
    final resendLabel = _resendSeconds > 0
        ? 'Resend code in 00:${_resendSeconds.toString().padLeft(2, '0')}'
        : 'Resend code';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PaxiSurface(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: PaxiColors.gold.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: PaxiColors.gold.withValues(alpha: 0.25),
                  ),
                ),
                child: Icon(
                  deviceCode
                      ? Icons.phonelink_lock_outlined
                      : Icons.mark_email_read_outlined,
                  color: PaxiColors.goldOnDark,
                  size: 31,
                ),
              ),
              const SizedBox(height: 14),
              PaxiStatusChip(
                label: deviceCode ? 'SECURE SIGN-IN' : 'EMAIL VERIFICATION',
                icon: Icons.verified_user_outlined,
              ),
              const SizedBox(height: 12),
              Text(
                deviceCode ? 'Your password is confirmed' : 'Check your inbox',
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 7),
              Text(
                deviceCode
                    ? 'We sent a one-time sign-in code to:'
                    : 'We sent a verification code to:',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: PaxiColors.textSecondary,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: PaxiColors.background,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: PaxiColors.border),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.mail_outline_rounded,
                      size: 18,
                      color: PaxiColors.goldOnDark,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        recipient,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: PaxiColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Text(
                deviceCode
                    ? 'The code expires in 10 minutes. Check Inbox, Spam or Promotions if you cannot find it.'
                    : 'Check Inbox, Spam or Promotions if the email is not visible.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: PaxiColors.textTertiary,
                  fontSize: 12,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        _fieldLabel(label),
        TextField(
          controller: _codeController,
          enabled: !_busy,
          autofocus: true,
          autofillHints: const [AutofillHints.oneTimeCode],
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          textAlign: TextAlign.center,
          maxLength: maxLength,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(maxLength),
          ],
          style: TextStyle(
            fontSize: deviceCode ? 28 : 24,
            fontWeight: FontWeight.w800,
            letterSpacing: deviceCode ? 11 : 7,
          ),
          decoration: InputDecoration(
            hintText: deviceCode ? '• • • • • •' : 'Enter your code',
            counterText: '',
            filled: true,
            fillColor: PaxiColors.card,
            contentPadding: const EdgeInsets.symmetric(
              vertical: 17,
              horizontal: 14,
            ),
          ),
          onSubmitted: (_) => _verifyEmailCode(),
        ),
        const SizedBox(height: 18),
        _primaryButton(
          deviceCode ? 'Verify and continue' : 'Verify code',
          _verifyEmailCode,
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: _busy || _resendSeconds > 0 ? null : _resendCode,
          child: Text(resendLabel),
        ),
        TextButton(
          onPressed: _busy ? null : _backToSignIn,
          child: Text(
            deviceCode ? 'Use a different account' : 'Back to sign in',
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Never share this code with anyone. PAXI support will never ask you for it.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: PaxiColors.textTertiary,
            fontSize: 11,
            height: 1.45,
          ),
        ),
      ],
    );
  }

  Widget _buildResetPassword() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _fieldLabel('New password'),
        TextField(
          controller: _passwordController,
          obscureText: !_passwordVisible,
          decoration: InputDecoration(
            hintText: 'At least 8 characters',
            suffixIcon: IconButton(
              onPressed: () =>
                  setState(() => _passwordVisible = !_passwordVisible),
              icon: Icon(
                _passwordVisible
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
              ),
            ),
          ),
        ),
        const SizedBox(height: 15),
        _fieldLabel('Confirm new password'),
        TextField(
          controller: _confirmPasswordController,
          obscureText: !_passwordVisible,
          decoration: const InputDecoration(
            hintText: 'Enter the new password again',
          ),
        ),
        const SizedBox(height: 20),
        _primaryButton('Update password', _saveNewPassword),
        TextButton(
          onPressed: _busy ? null : _backToSignIn,
          child: const Text('Cancel'),
        ),
      ],
    );
  }

  Widget _fieldLabel(String value) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Text(
      value,
      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
    ),
  );

  Widget _primaryButton(String text, VoidCallback onPressed) => SizedBox(
    width: double.infinity,
    child: FilledButton(
      onPressed: _busy ? null : onPressed,
      child: _busy
          ? Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Color(0xFF15120A),
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    _busyLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            )
          : Text(text),
    ),
  );
}
