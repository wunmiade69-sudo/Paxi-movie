import 'package:flutter_test/flutter_test.dart';
import 'package:movieplayer/config/app_config.dart';

void main() {
  group('AppConfig', () {
    test('loads the registered Client ID in a development build', () {
      final config = AppConfig.fromEnvironment();

      expect(config.environment, 'development');
      expect(config.isTraktConfigured, isTrue);
    });

    test('accepts a configured Trakt Client ID', () {
      const config = AppConfig(
        supabaseUrl: 'https://example.supabase.co',
        supabasePublishableKey: 'sb_publishable_example',
        traktClientId: '12345678901234567890123456789012',
        environment: 'development',
      );

      expect(config.isTraktConfigured, isTrue);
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
