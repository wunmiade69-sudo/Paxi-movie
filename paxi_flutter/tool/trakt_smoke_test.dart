import '../lib/config/app_config.dart';
import '../lib/features/catalogue/data/trakt_api_client.dart';

/// Makes real read-only requests to every public Trakt endpoint PAXI uses.
/// Run with: dart run tool/trakt_smoke_test.dart
Future<void> main() async {
  final config = AppConfig.fromEnvironment();
  if (!config.isTraktConfigured) {
    print('FAIL Trakt is not configured. Set TRAKT_CLIENT_ID and retry.');
    throw StateError('Missing Trakt Client ID.');
  }

  final client = TraktApiClient(clientId: config.traktClientId);
  var failed = false;
  try {
    final checks = <(String, Future<int> Function())>[
      (
        'Trending Movies',
        () async => (await client.trendingMovies(limit: 3)).length,
      ),
      (
        'Trending TV Shows',
        () async => (await client.trendingShows(limit: 3)).length,
      ),
      (
        'Popular Movies',
        () async => (await client.popularMovies(limit: 3)).length,
      ),
      (
        'Popular TV Shows',
        () async => (await client.popularShows(limit: 3)).length,
      ),
      (
        'Drama Movies',
        () async => (await client.popularMovies(genre: 'drama', limit: 3)).length,
      ),
      (
        'Recent Movie Releases',
        () async => (await client.recentMovieReleases(days: 30, limit: 3)).length,
      ),
      (
        'Movie Search',
        () async => (await client.searchTitles(
          'The Matrix',
          mediaType: 'movie',
          limit: 3,
        )).length,
      ),
      (
        'TV Show Search',
        () async => (await client.searchTitles(
          'Breaking Bad',
          mediaType: 'show',
          limit: 3,
        )).length,
      ),
      (
        'Combined Search',
        () async => (await client.searchTitles(
          'The Office',
          mediaType: 'all',
          limit: 4,
        )).length,
      ),
    ];

    for (final check in checks) {
      try {
        final count = await check.$2();
        if (count == 0) {
          failed = true;
          print('FAIL ${check.$1}: no results returned.');
        } else {
          print('PASS ${check.$1}: $count result(s).');
        }
      } on Object catch (error) {
        failed = true;
        print('FAIL ${check.$1}: $error');
      }
    }
  } finally {
    client.close();
  }

  if (failed) {
    throw StateError('One or more Trakt smoke checks failed.');
  }
  print('All PAXI Trakt catalogue checks passed.');
}
