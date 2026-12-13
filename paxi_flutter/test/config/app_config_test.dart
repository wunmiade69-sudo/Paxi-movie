import 'package:flutter_test/flutter_test.dart';
import 'package:movieplayer/config/app_config.dart';

void main() {
  group('AppConfig', () {
    test('loads the registered Client ID in a development build', () {
      final config = AppConfig.fromEnvironment();

      expect(config.environment, 'development');
      expect(config.isTraktConfigured, isTrue);
      expect(config.isSupabaseConfigured, isTrue);
    });

    test('accepts a Supabase publishable key for client access', () {
      const config = AppConfig(
        supabaseUrl: 'https://example.supabase.co',
        supabasePublishableKey: 'sb_publishable_example',
        traktClientId: '12345678901234567890123456789012',
        environment: 'development',
      );

      expect(config.isSupabaseConfigured, isTrue);
    });

    test('continues to accept a legacy anon JWT for existing clients', () {
      const config = AppConfig(
        supabaseUrl: 'https://example.supabase.co',
        supabasePublishableKey:
            'eyJhbGciOiJIUzI1NiJ9.eyJyb2xlIjoiYW5vbiJ9.signature',
        traktClientId: '12345678901234567890123456789012',
        environment: 'development',
      );

      expect(config.isSupabaseConfigured, isTrue);
    });

    test('rejects a Supabase secret key in a Flutter client', () {
      const config = AppConfig(
        supabaseUrl: 'https://example.supabase.co',
        supabasePublishableKey: 'sb_secret_do_not_use_in_flutter',
        traktClientId: '12345678901234567890123456789012',
        environment: 'development',
      );

      expect(config.isSupabaseConfigured, isFalse);
    });

    test('recognizes the registered development Client ID', () {
      const config = AppConfig(
        supabaseUrl: '',
        supabasePublishableKey: '',
        traktClientId: 'oDcMZjLyJy-goy9mOZz33MROlZDpSYDCNayPgKBz5aM',
        environment: 'development',
      );

      expect(config.isTraktConfigured, isTrue);
    });

    test('keeps Trakt discovery disabled when no ID is configured', () {
      const config = AppConfig(
        supabaseUrl: 'https://example.supabase.co',
        supabasePublishableKey: 'sb_publishable_example',
        traktClientId: '',
        environment: 'development',
      );

      expect(config.isTraktConfigured, isFalse);
    });
  });
}
