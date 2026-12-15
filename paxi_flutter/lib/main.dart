import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:media_kit/media_kit.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app_providers.dart';
import 'app/paxi_app.dart';
import 'config/app_config.dart';
import 'core/storage/paxi_secure_storage.dart';
import 'features/downloads/data/download_repository.dart';
import 'features/downloads/data/paxi_download_manager.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();

  final config = AppConfig.fromEnvironment();
  String? startupError;

  if (config.isSupabaseConfigured) {
    try {
      await Supabase.initialize(
        url: config.supabaseUrl,
        publishableKey: config.supabasePublishableKey,
        authOptions: FlutterAuthClientOptions(
          localStorage: PaxiSecureStorage(),
        ),
      );
    } catch (_) {
      // Keep the shell available so configuration/network problems are visible.
      startupError =
          'Supabase could not be initialized. Check app configuration and network access.';
    }
  }

  await PaxiDownloadManager.instance.initialize(
    config.isSupabaseConfigured && startupError == null
        ? DownloadRepository(Supabase.instance.client)
        : null,
  );

  runApp(
    ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(config),
        startupErrorProvider.overrideWithValue(startupError),
      ],
      child: const PaxiApp(),
    ),
  );
}
