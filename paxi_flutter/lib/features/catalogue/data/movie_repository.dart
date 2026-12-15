import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/movie.dart';

class MovieRepository {
  const MovieRepository(this._client);

  final SupabaseClient _client;

  Future<List<Movie>> getLatestPublished({int limit = 20}) async {
    final safeLimit = limit.clamp(1, 50).toInt();
    final rows = await _client
        .from('movies')
        .select(
          'id,title,slug,description,year,duration_seconds,rating,language,country,'
          'is_premium,is_featured,poster_url,backdrop_url,poster_asset_id,backdrop_asset_id,download_asset_id,preview_asset_id,download_price_kobo,download_currency',
        )
        .eq('is_published', true)
        .eq('status', 'published')
        .order('created_at', ascending: false)
        .limit(safeLimit);

    return _mapPublishedRows(rows);
  }

  Future<List<Movie>> searchPublished(String phrase, {int limit = 30}) async {
    final query = phrase.trim();
    if (query.isEmpty) return const [];

    final escaped = query
        .replaceAll('\\', '\\\\')
        .replaceAll('%', '\\%')
        .replaceAll('_', '\\_');
    final rows = await _client
        .from('movies')
        .select(
          'id,title,slug,description,year,duration_seconds,rating,language,country,'
          'is_premium,is_featured,poster_url,backdrop_url,download_asset_id,preview_asset_id,download_price_kobo,download_currency',
        )
        .eq('is_published', true)
        .eq('status', 'published')
        .ilike('title', '%$escaped%')
        .order('created_at', ascending: false)
        .limit(limit.clamp(1, 50).toInt());

    return rows
        .map((row) => Movie.fromMap(Map<String, dynamic>.from(row)))
        .toList(growable: false);
  }
  Future<List<Movie>> _mapPublishedRows(List<dynamic> rawRows) async {
    final rows = rawRows
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList(growable: false);
    final idsNeedingArtwork = rows
        .where((row) =>
            row['poster_asset_id'] is String ||
            row['backdrop_asset_id'] is String)
        .map((row) => row['id'])
        .whereType<String>()
        .toList(growable: false);

    if (idsNeedingArtwork.isNotEmpty) {
      try {
        final response = await _client.functions.invoke(
          'resolve-movie-artwork',
          body: {'movieIds': idsNeedingArtwork},
        );
        final payload = response.data;
        final rawArtwork = payload is Map ? payload['data'] : null;
        if (rawArtwork is List) {
          final artworkByMovieId = <String, Map<String, dynamic>>{};
          for (final item in rawArtwork) {
            if (item is Map && item['movieId'] is String) {
              artworkByMovieId[item['movieId'] as String] =
                  Map<String, dynamic>.from(item);
            }
          }
          for (final row in rows) {
            final artwork = artworkByMovieId[row['id']];
            if (artwork == null) continue;
            final posterUrl = artwork['posterUrl'];
            final backdropUrl = artwork['backdropUrl'];
            if (posterUrl is String && posterUrl.startsWith('https://')) {
              row['poster_url'] = posterUrl;
            }
            if (backdropUrl is String && backdropUrl.startsWith('https://')) {
              row['backdrop_url'] = backdropUrl;
            }
          }
        }
      } catch (_) {
        // Keep the already-public HTTPS artwork URLs if signed resolution
        // is unavailable. Artwork resolution must never hide movie titles.
      }
    }

    return rows.map(Movie.fromMap).toList(growable: false);
  }

}
