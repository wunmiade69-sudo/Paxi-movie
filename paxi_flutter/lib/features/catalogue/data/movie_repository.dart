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
          'is_premium,is_featured,poster_url,backdrop_url,download_asset_id,preview_asset_id,download_price_kobo,download_currency',
        )
        .eq('is_published', true)
        .eq('status', 'published')
        .order('created_at', ascending: false)
        .limit(safeLimit);

    return rows
        .map((row) => Movie.fromMap(Map<String, dynamic>.from(row)))
        .toList(growable: false);
  }

  Future<Movie> getPublishedBySlug(String slug) async {
    final normalizedSlug = slug.trim();
    if (normalizedSlug.isEmpty) {
      throw ArgumentError.value(slug, 'slug', 'must not be empty');
    }

    final row = await _client
        .from('movies')
        .select(
          'id,title,slug,description,year,duration_seconds,rating,language,country,'
          'is_premium,is_featured,poster_url,backdrop_url,download_asset_id,preview_asset_id,download_price_kobo,download_currency',
        )
        .eq('slug', normalizedSlug)
        .eq('is_published', true)
        .eq('status', 'published')
        .maybeSingle();

    if (row == null) {
      throw StateError('This movie is not currently available in PAXI Movie.');
    }

    return Movie.fromMap(Map<String, dynamic>.from(row));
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
}
