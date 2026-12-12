import 'package:flutter_test/flutter_test.dart';
import 'package:movieplayer/features/auth/domain/auth_validation.dart';
import 'package:movieplayer/features/auth/domain/paxi_profile.dart';

void main() {
  group('AuthValidation', () {
    test('normalizes email addresses', () {
      expect(
        AuthValidation.normalizeEmail('  Movie.User@Example.COM  '),
        'movie.user@example.com',
      );
    });

    test('accepts normal email addresses and rejects malformed values', () {
      expect(AuthValidation.isValidEmail('member@example.com'), isTrue);
      expect(AuthValidation.isValidEmail('not-an-email'), isFalse);
      expect(AuthValidation.isValidEmail('member@'), isFalse);
    });

    test('display name must be 2 to 80 characters after trimming', () {
      expect(AuthValidation.isValidDisplayName('Paxi Member'), isTrue);
      expect(AuthValidation.isValidDisplayName('  A  '), isFalse);
      expect(
        AuthValidation.isValidDisplayName(List.filled(81, 'x').join()),
        isFalse,
      );
    });

    test('requires an eight-character password minimum', () {
      expect(AuthValidation.isValidPassword('12345678'), isTrue);
      expect(AuthValidation.isValidPassword('short'), isFalse);
    });

    test('email code accepts configured 6 to 10 digit lengths', () {
      for (final code in [
        '123456',
        '1234567',
        '12345678',
        '123456789',
        '1234567890',
      ]) {
        expect(AuthValidation.isValidEmailCode(code), isTrue, reason: code);
      }
      expect(AuthValidation.isValidEmailCode('12345'), isFalse);
      expect(AuthValidation.isValidEmailCode('12345a'), isFalse);
    });

    test('new-device security code requires exactly six digits', () {
      expect(AuthValidation.isValidDeviceCode('004219'), isTrue);
      expect(AuthValidation.isValidDeviceCode('4219'), isFalse);
      expect(AuthValidation.isValidDeviceCode('1234567'), isFalse);
    });
  });

  group('PaxiProfile', () {
    test('maps profile data without exposing writable role controls', () {
      final profile = PaxiProfile.fromJson({
        'id': 'profile-id',
        'user_id': 'auth-user-id',
        'display_name': 'Paxi Member',
        'avatar_url': null,
        'phone': '+2348000000000',
        'phone_verified': false,
        'role': 'user',
      });
      expect(profile.id, 'profile-id');
      expect(profile.userId, 'auth-user-id');
      expect(profile.displayName, 'Paxi Member');
      expect(profile.phoneVerified, isFalse);
      expect(profile.role, 'user');
    });
  });
}
