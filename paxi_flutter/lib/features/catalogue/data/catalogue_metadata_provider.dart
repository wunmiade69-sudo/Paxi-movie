import '../domain/trakt_title.dart';

/// Provider boundary for third-party discovery metadata. PAXI's own published
/// movie and media tables remain the source of truth for playable content.
abstract interface class CatalogueMetadataProvider {
  Future<List<TraktTitle>> trendingMovies({int limit = 20});
  Future<List<TraktTitle>> trendingShows({int limit = 20});
  Future<List<TraktTitle>> popularMovies({
    String? genre,
    int limit = 20,
  });
  Future<List<TraktTitle>> popularShows({
    String? genre,
    int limit = 20,
  });
  Future<List<TraktTitle>> recentMovieReleases({
    int days = 30,
    int limit = 20,
  });
  Future<List<TraktTitle>> searchTitles(
    String phrase, {
    String mediaType = 'all',
    int limit = 20,
    String? genre,
  });
  void close();
}
