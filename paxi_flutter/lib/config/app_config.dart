class AppConfig {
  static const _developmentTraktClientId =
      'oDcMZjLyJy-goy9mOZz33MROlZDpSYDCNayPgKBz5aM';

  // Supabase publishable keys are designed for public client applications.
  // Never place a Supabase secret/service_role key in Flutter.
  static const _defaultSupabaseUrl =
      'https://xdsnggarnjxqesascjhf.supabase.co';
  static const _defaultSupabasePublishableKey =
      'sb_publishable_zQQu-U03Dkf8RwWIDaqKkA_oE3MRMap';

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

  bool get isSupabaseConfigured {
    final key = supabasePublishableKey.trim();
    final isPublishableKey = key.startsWith('sb_publishable_');
    // Keep existing deployments using the legacy anon JWT compatible.
    final isLegacyAnonKey =
        key.startsWith('eyJ') && key.split('.').length == 3;

    return supabaseUrl.startsWith('https://') &&
        (isPublishableKey || isLegacyAnonKey);
  }

  bool get isTraktConfigured {
    final id = traktClientId.trim();
    final looksConfigured =
        id.length >= 20 &&
        !id.startsWith('PASTE_') &&
        !id.contains('REPLACE');
    if (!looksConfigured) return false;

    // Do not accidentally ship the development app's Client ID in a
    // production build. Trakt issues a separate ID after production access
    // is granted.
    if (isProduction && id == _developmentTraktClientId) return false;
    return true;
  }

  bool get isProduction => environment == 'production';

  factory AppConfig.fromEnvironment() {
    const environment = String.fromEnvironment(
      'APP_ENV',
      defaultValue: 'development',
    );
    const configuredTraktId = String.fromEnvironment('TRAKT_CLIENT_ID');
    const configuredPublishableKey =
        String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
    const configuredLegacyAnonKey =
        String.fromEnvironment('SUPABASE_ANON_KEY');

    return AppConfig(
      supabaseUrl: const String.fromEnvironment(
        'SUPABASE_URL',
        defaultValue: _defaultSupabaseUrl,
      ),
      supabasePublishableKey: configuredPublishableKey.isNotEmpty
          ? configuredPublishableKey
          : configuredLegacyAnonKey.isNotEmpty
          ? configuredLegacyAnonKey
          : _defaultSupabasePublishableKey,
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
