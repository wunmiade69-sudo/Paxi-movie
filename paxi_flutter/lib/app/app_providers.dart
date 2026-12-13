import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/app_config.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/auth/domain/paxi_profile.dart';
import '../features/catalogue/data/catalogue_metadata_provider.dart';
import '../features/catalogue/data/trakt_api_client.dart';
import '../features/catalogue/domain/trakt_title.dart';
import '../features/downloads/data/download_repository.dart';
import '../features/downloads/data/paxi_download_manager.dart';

final appConfigProvider = Provider<AppConfig>(
  (ref) => throw UnimplementedError('AppConfig must be supplied at startup.'),
);

final startupErrorProvider = Provider<String?>((ref) => null);

final supabaseClientProvider = Provider<SupabaseClient?>((ref) {
  final config = ref.watch(appConfigProvider);
  if (!config.isSupabaseConfigured || ref.watch(startupErrorProvider) != null) {
    return null;
  }
  try {
    return Supabase.instance.client;
  } on StateError {
    return null;
  }
});

final authStateChangesProvider = StreamProvider<AuthState>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return const Stream<AuthState>.empty();
  return client.auth.onAuthStateChange;
});

final paxiProfileProvider = FutureProvider.autoDispose<PaxiProfile?>((
  ref,
) async {
  final client = ref.watch(supabaseClientProvider);
  if (client == null || client.auth.currentSession == null) return null;
  return PaxiAuthRepository(client).ensureMyProfile();
});

final downloadRepositoryProvider = Provider<DownloadRepository?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return null;
  return DownloadRepository(client);
});

final catalogueMetadataProvider = Provider<CatalogueMetadataProvider?>((ref) {
  final config = ref.watch(appConfigProvider);
  if (!config.isTraktConfigured) return null;
  final client = TraktApiClient(clientId: config.traktClientId);
  ref.onDispose(client.close);
  return client;
});

final trendingMoviesProvider = FutureProvider<List<TraktTitle>>((ref) async {
  final client = ref.watch(catalogueMetadataProvider);
  if (client == null) {
    throw StateError('Add TRAKT_CLIENT_ID to connect the movie catalogue.');
  }
  return client.trendingMovies();
});

final popularMoviesProvider =
    FutureProvider.family<List<TraktTitle>, String?>((ref, genre) async {
  final client = ref.watch(catalogueMetadataProvider);
  if (client == null) {
    throw StateError('Add TRAKT_CLIENT_ID to connect the movie catalogue.');
  }
  return client.popularMovies(genre: genre);
});

final popularShowsProvider =
    FutureProvider.family<List<TraktTitle>, String?>((ref, genre) async {
  final client = ref.watch(catalogueMetadataProvider);
  if (client == null) {
    throw StateError('Add TRAKT_CLIENT_ID to connect the movie catalogue.');
  }
  return client.popularShows(genre: genre);
});

final recentMovieReleasesProvider =
    FutureProvider<List<TraktTitle>>((ref) async {
  final client = ref.watch(catalogueMetadataProvider);
  if (client == null) {
    throw StateError('Add TRAKT_CLIENT_ID to connect the movie catalogue.');
  }
  return client.recentMovieReleases();
});

final trendingShowsProvider = FutureProvider<List<TraktTitle>>((ref) async {
  final client = ref.watch(catalogueMetadataProvider);
  if (client == null) {
    throw StateError('Add TRAKT_CLIENT_ID to connect the movie catalogue.');
  }
  return client.trendingShows();
});

final searchTraktTitlesProvider =
    FutureProvider.family<
      List<TraktTitle>,
      ({String phrase, String mediaType, String? genre})
    >((ref, request) async {
      final client = ref.watch(catalogueMetadataProvider);
      if (client == null) {
        throw StateError('Add TRAKT_CLIENT_ID to connect the movie catalogue.');
      }
      return client.searchTitles(
        request.phrase,
        mediaType: request.mediaType,
        genre: request.genre,
      );
    });

final paxiDownloadManagerProvider = Provider<PaxiDownloadManager>(
  (ref) => PaxiDownloadManager.instance,
);

final paxiDownloadsProvider = StreamProvider<List<PaxiDownloadEntry>>((ref) {
  ref.watch(authStateChangesProvider);
  final ownerUserId = ref.watch(supabaseClientProvider)?.auth.currentUser?.id;
  final manager = ref.watch(paxiDownloadManagerProvider);
  manager.onSessionChanged();
  return manager.watchDownloads(ownerUserId: ownerUserId);
});
