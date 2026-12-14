import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

class ContentAccessException implements Exception {
  const ContentAccessException(this.message, {this.code, this.statusCode});

  final String message;
  final String? code;
  final int? statusCode;

  @override
  String toString() => message;
}

class AuthorizedMedia {
  const AuthorizedMedia({
    required this.url,
    required this.title,
    this.contentType,
    this.expiresAt,
    this.contentLength,
  });

  final String url;
  final String title;
  final String? contentType;
  final DateTime? expiresAt;
  final int? contentLength;

  factory AuthorizedMedia.fromMap(Map<String, dynamic> map, {required String fallbackTitle}) {
    final rawUrl = map['url'];
    final uri = rawUrl is String ? Uri.tryParse(rawUrl) : null;
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      throw const ContentAccessException('PAXI did not return a secure playback link.');
    }
    return AuthorizedMedia(
      url: uri.toString(),
      title: map['title'] is String ? map['title'] as String : fallbackTitle,
      contentType: map['contentType'] as String?,
      expiresAt: DateTime.tryParse(map['expiresAt'] as String? ?? ''),
      contentLength: _asInt(map['contentLength']),
    );
  }

  static int? _asInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.round();
    if (value is String) return int.tryParse(value);
    return null;
  }
}

class ContentAccessRepository {
  const ContentAccessRepository(this._client);

  final SupabaseClient _client;

  Future<AuthorizedMedia> authorizeStream(String movieId, String title) =>
      _authorize('authorize-stream', {'movieId': movieId}, title);

  Future<AuthorizedMedia> authorizePreview({
    required String movieId,
    required String assetId,
    required String title,
  }) =>
      _authorize(
        'authorize-preview',
        {'movieId': movieId, 'assetId': assetId},
        title,
      );

  Future<AuthorizedMedia> _authorize(
    String functionName,
    Map<String, dynamic> body,
    String title,
  ) async {
    if (_client.auth.currentSession == null) {
      throw const ContentAccessException('Sign in to your PAXI account to watch this title.');
    }
    try {
      final response = await _client.functions.invoke(functionName, body: body);
      final payload = _payload(response.data);
      if (payload['error'] is String) {
        throw ContentAccessException(
          payload['error'] as String,
          code: payload['code'] as String?,
        );
      }
      return AuthorizedMedia.fromMap(payload, fallbackTitle: title);
    } catch (error) {
      if (error is ContentAccessException) rethrow;
      final dynamic exception = error;
      Map<String, dynamic> details = {};
      int? statusCode;
      try {
        final rawDetails = exception.details;
        if (rawDetails is Map) details = Map<String, dynamic>.from(rawDetails);
        final rawStatus = exception.status;
        if (rawStatus is int) statusCode = rawStatus;
      } catch (_) {}
      throw ContentAccessException(
        details['error'] is String
            ? details['error'] as String
            : _friendlyMessage(details['code'] as String?) ??
                error.toString().replaceFirst('FunctionException: ', ''),
        code: details['code'] as String?,
        statusCode: statusCode,
      );
    }
  }

  static Map<String, dynamic> _payload(dynamic value) {
    if (value is Map) {
      final map = Map<String, dynamic>.from(value);
      final nested = map['data'] ?? map['result'];
      if (nested is Map) return Map<String, dynamic>.from(nested);
      if (nested is String) {
        try {
          return _payload(jsonDecode(nested));
        } catch (_) {}
      }
      return map;
    }
    if (value is String) {
      try {
        return _payload(jsonDecode(value));
      } catch (_) {}
    }
    return <String, dynamic>{};
  }

  static String? _friendlyMessage(String? code) {
    return switch (code) {
      'RIGHTS_RECORD_REQUIRED' => 'This title is awaiting an approved distribution licence.',
      'RIGHTS_NOT_APPROVED' => 'This title is not yet cleared for distribution.',
      'RIGHTS_WINDOW_INACTIVE' => 'The distribution licence for this title is not currently active.',
      'RIGHTS_TERRITORY_NOT_ALLOWED' => 'This title is not licensed in your current country.',
      'RIGHTS_COUNTRY_UNVERIFIED' => 'PAXI could not verify your country for this title.',
      'RIGHTS_PERMISSION_NOT_GRANTED' => 'The licence does not allow this action.',
      'RIGHTS_PERMISSION_REVIEW_REQUIRED' => 'This title has licence conditions that need review.',
      'RIGHTS_CHECK_UNAVAILABLE' => 'PAXI could not verify this title’s distribution rights. Try again.',
      'PREMIUM_REQUIRED' => 'A PAXI Premium subscription is required to stream this title.',
      'STREAM_NOT_READY' => 'Online playback is not ready for this title yet.',
      'MOVIE_UNAVAILABLE' => 'This title is not currently available.',
      _ => null,
    };
  }
}
