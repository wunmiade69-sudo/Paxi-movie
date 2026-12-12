class AppConfig {
  static const _developmentTraktClientId =
      'oDcMZjLyJy-goy9mOZz33MROlZDpSYDCNayPgKBz5aM';

  const AppConfig({
    required this.supabaseUrl,
    required this.supabasePublishableKey,
    required this.traktClientId,
    required this.environment,
  });

  final String supabaseUrl;
  final String supabasePublishableKey;
  final String traktClientId;
  final String environment;

  bool get isSupabaseConfigured =>
      supabaseUrl.startsWith('https://') &&
      supabasePublishableKey.startsWith('sb_publishable_');

  bool get isTraktConfigured {
    final id = traktClientId.trim();
    return id.length >= 20 &&
        !id.startsWith('PASTE_') &&
        !id.contains('REPLACE');
  }

  bool get isProduction => environment == 'production';

  factory AppConfig.fromEnvironment() {
    const environment = String.fromEnvironment(
      'APP_ENV',
      defaultValue: 'development',
    );
    const configuredTraktId = String.fromEnvironment('TRAKT_CLIENT_ID');
    return AppConfig(
      supabaseUrl: const String.fromEnvironment('SUPABASE_URL'),
      supabasePublishableKey: const String.fromEnvironment(
        'SUPABASE_PUBLISHABLE_KEY',
      ),
      // The supplied Development app ID is a safe local default only. A
      // production build must pass its own Trakt Production Client ID.
      traktClientId: configuredTraktId.isNotEmpty
          ? configuredTraktId
          : environment == 'development'
          ? _developmentTraktClientId
          : '',
      environment: environment,
    );
  }
}
