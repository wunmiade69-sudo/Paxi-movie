import 'package:flutter_test/flutter_test.dart';
import 'package:movieplayer/config/app_config.dart';

void main() {
  const developmentClientId = 'oDcMZjLyJy-goy9mOZz33MROlZDpSYDCNayPgKBz5aM';

  AppConfig config({
    required String clientId,
    required String environment,
  }) {
    return AppConfig(
      supabaseUrl: 'https://example.supabase.co',
      supabasePublishableKey: 'sb_publishable_example',
      traktClientId: clientId,
      environment: environment,
    );
  }

  group('AppConfig Trakt configuration', () {
    test('accepts the configured development Client ID in development', () {
      expect(
        config(
          clientId: developmentClientId,
          environment: 'development',
        ).isTraktConfigured,
        isTrue,
      );
    });

    test('rejects the development Client ID in production', () {
      expect(
        config(
          clientId: developmentClientId,
          environment: 'production',
        ).isTraktConfigured,
        isFalse,
      );
    });

    test('accepts a separate production Client ID', () {
      expect(
        config(
          clientId: 'production-trakt-client-id-1234567890',
          environment: 'production',
        ).isTraktConfigured,
        isTrue,
      );
    });

    test('rejects blank and placeholder Client IDs', () {
      expect(
        config(clientId: '', environment: 'development').isTraktConfigured,
        isFalse,
      );
      expect(
        config(
          clientId: 'PASTE_YOUR_PRODUCTION_TRAKT_CLIENT_ID',
          environment: 'production',
        ).isTraktConfigured,
        isFalse,
      );
    });
  });
}
