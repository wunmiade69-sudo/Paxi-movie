import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../domain/trakt_title.dart';
import 'catalogue_metadata_provider.dart';

class TraktApiException implements Exception {
  const TraktApiException(
    this.message, {
    this.statusCode,
    this.retryAfterSeconds,
  });

  final String message;
  final int? statusCode;
  final int? retryAfterSeconds;

  @override
  String toString() => message;
}

/// Read-only Trakt catalogue client. The Client ID is public API identity,
/// not a server secret; do not add a Trakt Client Secret to the mobile app.
class TraktApiClient implements CatalogueMetadataProvider {
  TraktApiClient({required String clientId, HttpClient? httpClient})
    : _clientId = clientId.trim(),
      _httpClient = httpClient ?? HttpClient();

  static const _baseHost = 'api.trakt.tv';
  static const _cacheDuration = Duration(minutes: 10);
  final String _clientId;
  final HttpClient _httpClient;
  final Map<String, _CachedTitles> _cache = {};
  final Map<String, Future<List<TraktTitle>>> _pending = {};

  @override
  Future<List<TraktTitle>> trendingMovies({int limit = 20}) =>
      _getTitles('/movies/trending', mediaType: 'movie', limit: limit);

  @override
  Future<List<TraktTitle>> trendingShows({int limit = 20}) =>
      _getTitles('/shows/trending', mediaType: 'show', limit: limit);

  @override
  Future<List<TraktTitle>> popularMovies({
    String? genre,
    int limit = 20,
  }) => _getTitles(
    '/movies/popular',
    mediaType: 'movie',
    limit: limit,
    genre: genre,
  );

  @override
  Future<List<TraktTitle>> popularShows({
    String? genre,
    int limit = 20,
  }) => _getTitles(
    '/shows/popular',
    mediaType: 'show',
    limit: limit,
    genre: genre,
  );

  @override
  Future<List<TraktTitle>> recentMovieReleases({
    int days = 30,
    int limit = 20,
  }) {
    final safeDays = days.clamp(1, 33).toInt();
    final startDate = DateTime.now()
        .subtract(Duration(days: safeDays))
        .toIso8601String()
        .substring(0, 10);
    return _getTitles(
      '/calendars/all/movies/$startDate/$safeDays',
      mediaType: 'movie',
      limit: limit,
    );
  }

  @override
  Future<List<TraktTitle>> searchTitles(
    String phrase, {
    String mediaType = 'all',
    int limit = 20,
    String? genre,
  }) async {
    final query = phrase.trim();
    if (query.isEmpty) return const [];
    final safeLimit = limit.clamp(1, 30).toInt();

    if (mediaType == 'movie') {
      return _getTitles(
        '/search/movie',
        mediaType: 'movie',
        limit: safeLimit,
        query: query,
        genre: genre,
      );
    }
    if (mediaType == 'show') {
      return _getTitles(
        '/search/show',
        mediaType: 'show',
        limit: safeLimit,
        query: query,
        genre: genre,
      );
    }
    if (mediaType != 'all') {
      throw ArgumentError.value(
        mediaType,
        'mediaType',
        'Use all, movie or show.',
      );
    }

    final results = await Future.wait([
      _getTitles(
        '/search/movie',
        mediaType: 'movie',
        limit: safeLimit,
        query: query,
        genre: genre,
      ),
      _getTitles(
        '/search/show',
        mediaType: 'show',
        limit: safeLimit,
        query: query,
        genre: genre,
      ),
    ]);

    // Interleave both relevance-ranked result lists. Movie results must not
    // crowd all TV results out of the All filter.
    final combined = <TraktTitle>[];
    final movieResults = results[0];
    final showResults = results[1];
    for (
      var index = 0;
      index < movieResults.length || index < showResults.length;
      index++
    ) {
      if (index < movieResults.length) combined.add(movieResults[index]);
      if (index < showResults.length) combined.add(showResults[index]);
      if (combined.length >= safeLimit) break;
    }
    return combined.take(safeLimit).toList(growable: false);
  }

  Future<List<TraktTitle>> _getTitles(
    String path, {
    required String mediaType,
    required int limit,
    String? query,
    String? genre,
  }) {
    final safeLimit = limit.clamp(1, 30).toInt();
    final uri = Uri.https(_baseHost, path, {
      'extended': 'full',
      'page': '1',
      'limit': '$safeLimit',
      if (query != null) 'query': query,
      if (genre != null && genre.trim().isNotEmpty) 'genres': genre.trim(),
    });
    final cacheKey = uri.toString();
    final cached = _cache[cacheKey];
    if (cached != null &&
        DateTime.now().difference(cached.savedAt) < _cacheDuration) {
      return Future.value(cached.titles);
    }
    final inFlight = _pending[cacheKey];
    if (inFlight != null) return inFlight;

    final request = _fetchTitles(uri, mediaType: mediaType)
        .then((titles) {
          _cache[cacheKey] = _CachedTitles(DateTime.now(), titles);
          return titles;
        })
        .whenComplete(() {
          _pending.remove(cacheKey);
        });
    _pending[cacheKey] = request;
    return request;
  }

  Future<List<TraktTitle>> _fetchTitles(
    Uri uri, {
    required String mediaType,
  }) async {
    if (_clientId.isEmpty) {
      throw const TraktApiException(
        'Trakt is not connected yet. Add your free Trakt Client ID to the app configuration.',
      );
    }

    HttpClientResponse response;
    try {
      final request = await _httpClient
          .getUrl(uri)
          .timeout(const Duration(seconds: 20));
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      request.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      request.headers.set('trakt-api-version', '2');
      request.headers.set('trakt-api-key', _clientId);
      response = await request.close().timeout(const Duration(seconds: 25));
    } on TimeoutException {
      throw const TraktApiException(
        'The movie catalogue took too long to respond. Try again.',
      );
    } on SocketException {
      throw const TraktApiException(
        'You appear to be offline. Check your internet connection.',
      );
    } on HandshakeException {
      throw const TraktApiException(
        'A secure connection to the movie catalogue could not be made.',
      );
    }

    final body = await response.transform(utf8.decoder).join();
    if (response.statusCode == HttpStatus.tooManyRequests) {
      final retryAfter = int.tryParse(
        response.headers.value('retry-after') ?? '',
      );
      throw TraktApiException(
        'The catalogue is busy right now. Please try again shortly.',
        statusCode: response.statusCode,
        retryAfterSeconds: retryAfter,
      );
    }
    if (response.statusCode == HttpStatus.unauthorized ||
        response.statusCode == HttpStatus.forbidden) {
      throw TraktApiException(
        'The Trakt Client ID was not accepted. Check your API app registration and configuration.',
        statusCode: response.statusCode,
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw TraktApiException(
        'The movie catalogue is unavailable right now (HTTP ${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }

    final decoded = jsonDecode(body);
    if (decoded is! List) {
      throw const TraktApiException(
        'The movie catalogue returned an unexpected response.',
      );
    }
    final titles = <TraktTitle>[];
    for (final item in decoded) {
      if (item is! Map) continue;
      final row = Map<String, dynamic>.from(item);
      final nested = row[mediaType];
      final data = nested is Map ? Map<String, dynamic>.from(nested) : row;
      try {
        titles.add(TraktTitle.fromApi(data, mediaType: mediaType));
      } on FormatException {
        // Ignore malformed catalogue rows while preserving valid results.
      }
    }
    return titles;
  }

  @override
  void close() {
    _httpClient.close(force: true);
    _cache.clear();
    _pending.clear();
  }
}

class _CachedTitles {
  const _CachedTitles(this.savedAt, this.titles);
  final DateTime savedAt;
  final List<TraktTitle> titles;
}
