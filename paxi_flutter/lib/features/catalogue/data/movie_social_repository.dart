import 'package:supabase_flutter/supabase_flutter.dart';

class MovieSocialSummary {
  const MovieSocialSummary({
    required this.likeCount,
    required this.commentCount,
    required this.likedByUser,
  });

  final int likeCount;
  final int commentCount;
  final bool likedByUser;

  factory MovieSocialSummary.fromJson(Map<String, dynamic> json) {
    return MovieSocialSummary(
      likeCount: _asInt(json['like_count']),
      commentCount: _asInt(json['comment_count']),
      likedByUser: json['liked_by_user'] == true,
    );
  }
}

class MovieSocialComment {
  const MovieSocialComment({
    required this.id,
    required this.body,
    required this.displayName,
    required this.createdAt,
    this.avatarUrl,
  });

  final String id;
  final String body;
  final String displayName;
  final DateTime createdAt;
  final String? avatarUrl;

  factory MovieSocialComment.fromJson(Map<String, dynamic> json) {
    final rawAvatar = json['avatar_url'];
    final avatarUri = rawAvatar is String ? Uri.tryParse(rawAvatar) : null;
    final safeAvatar = avatarUri != null &&
            avatarUri.scheme == 'https' &&
            avatarUri.host.isNotEmpty
        ? avatarUri.toString()
        : null;

    return MovieSocialComment(
      id: json['id']?.toString() ?? '',
      body: json['body']?.toString() ?? '',
      displayName: (json['display_name'] as String?)?.trim().isNotEmpty == true
          ? (json['display_name'] as String).trim()
          : 'PAXI member',
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      avatarUrl: safeAvatar,
    );
  }
}

class MovieSocialRepository {
  const MovieSocialRepository(this._client);

  final SupabaseClient _client;

  Future<MovieSocialSummary> fetchSummary(String movieId) async {
    _requireSignedIn();
    final raw = await _client.rpc(
      'get_movie_social_summary',
      params: {'p_movie_id': movieId},
    );
    if (raw is! Map) {
      throw Exception('Community information is not available for this movie.');
    }
    return MovieSocialSummary.fromJson(Map<String, dynamic>.from(raw));
  }

  Future<List<MovieSocialComment>> fetchComments(
    String movieId, {
    int limit = 20,
  }) async {
    _requireSignedIn();
    final raw = await _client.rpc(
      'get_movie_comments',
      params: {
        'p_movie_id': movieId,
        'p_limit': limit.clamp(1, 50).toInt(),
      },
    );

    if (raw is! List) {
      throw Exception('PAXI could not load the comments for this movie.');
    }

    return raw
        .whereType<Map>()
        .map((row) => MovieSocialComment.fromJson(
              Map<String, dynamic>.from(row),
            ))
        .where((comment) => comment.id.isNotEmpty && comment.body.isNotEmpty)
        .toList(growable: false);
  }

  Future<MovieSocialSummary> setLiked(
    String movieId, {
    required bool liked,
  }) async {
    _requireSignedIn();
    final profileId = await _currentProfileId();

    if (liked) {
      await _client.from('movie_likes').upsert(
        {
          'profile_id': profileId,
          'movie_id': movieId,
        },
        onConflict: 'profile_id,movie_id',
        ignoreDuplicates: true,
      );
    } else {
      await _client
          .from('movie_likes')
          .delete()
          .eq('profile_id', profileId)
          .eq('movie_id', movieId);
    }

    return fetchSummary(movieId);
  }

  Future<void> addComment(String movieId, String rawBody) async {
    _requireSignedIn();
    final body = rawBody.trim();
    if (body.isEmpty) {
      throw Exception('Write a comment before posting.');
    }
    if (body.length > 1000) {
      throw Exception('Comments must be 1,000 characters or fewer.');
    }

    final profileId = await _currentProfileId();
    await _client.from('movie_comments').insert({
      'movie_id': movieId,
      'profile_id': profileId,
      'body': body,
    });
  }

  Future<String> _currentProfileId() async {
    final raw = await _client.rpc('ensure_my_profile');
    final row = raw is List && raw.isNotEmpty ? raw.first : raw;
    if (row is! Map || row['id'] is! String) {
      throw Exception('PAXI could not verify your account profile. Sign in again.');
    }
    return row['id'] as String;
  }

  void _requireSignedIn() {
    if (_client.auth.currentSession == null ||
        _client.auth.currentUser == null) {
      throw Exception('Sign in to your PAXI account to like or comment.');
    }
  }
}

int _asInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.round();
  if (value is String) return int.tryParse(value) ?? 0;
  return 0;
}
