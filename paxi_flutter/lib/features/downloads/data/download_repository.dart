import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

class DownloadServiceException implements Exception {
  const DownloadServiceException(
    this.message, {
    this.code,
    this.statusCode,
  });

  final String message;
  final String? code;
  final int? statusCode;

  @override
  String toString() => message;
}

class DownloadAuthorization {
  const DownloadAuthorization({
    required this.requestId,
    required this.ownerUserId,
    required this.url,
    required this.filename,
    this.contentType,
    this.contentLength,
    this.expiresAt,
    this.source,
    this.passExpiresAt,
  });

  final String requestId;
  final String ownerUserId;
  final String url;
  final String filename;
  final String? contentType;
  final int? contentLength;
  final DateTime? expiresAt;
  final String? source;
  final String? passExpiresAt;

  factory DownloadAuthorization.fromResponse(
    Map<String, dynamic> data, {
    required String ownerUserId,
  }) {
    final requestId = _firstString(data, const ['requestId', 'request_id']);
    final url = _firstString(data, const ['url', 'downloadUrl', 'signedUrl']);
    final uri = url == null ? null : Uri.tryParse(url);

    if (requestId == null || requestId.isEmpty) {
      throw const DownloadServiceException(
        'PAXI did not return a download request reference.',
      );
    }
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      throw const DownloadServiceException(
        'PAXI did not return a secure download address.',
      );
    }

    return DownloadAuthorization(
      requestId: requestId,
      ownerUserId: ownerUserId,
      url: uri.toString(),
      filename: _firstString(data, const ['filename', 'fileName']) ??
          'paxi-movie.mp4',
      contentType: _firstString(data, const ['contentType', 'content_type']),
      contentLength: _asInt(data['contentLength'] ?? data['content_length']),
      expiresAt: DateTime.tryParse(
        _firstString(data, const ['expiresAt', 'expires_at']) ?? '',
      ),
      source: _firstString(data, const ['source']),
      passExpiresAt: _firstString(
        data,
        const ['passExpiresAt', 'pass_expires_at'],
      ),
    );
  }

  static String? _firstString(Map<String, dynamic> data, List<String> keys) {
    for (final key in keys) {
      final value = data[key];
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }
    return null;
  }

  static int? _asInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.round();
    if (value is String) return int.tryParse(value);
    return null;
  }
}

class DownloadRepository {
  const DownloadRepository(this._client);

  final SupabaseClient _client;

  String? get currentUserId => _client.auth.currentUser?.id;

  Future<DownloadAuthorization> authorizeMovieDownload(String movieId) async {
    final userId = currentUserId;
    if (_client.auth.currentSession == null || userId == null) {
      throw const DownloadServiceException(
        'Sign in to your PAXI account before downloading.',
      );
    }

    try {
      final response = await _client.functions.invoke(
        'authorize-download',
        body: {'movieId': movieId},
      );
      return DownloadAuthorization.fromResponse(
        _payload(response.data),
        ownerUserId: userId,
      );
    } catch (error) {
      if (error is DownloadServiceException) rethrow;
      throw _toServiceException(error);
    }
  }

  Future<DownloadAuthorization> refreshMovieDownload({
    required String requestId,
    required String ownerUserId,
  }) async {
    _ensureSameUser(ownerUserId);
    try {
      final response = await _client.functions.invoke(
        'authorize-download',
        body: {'requestId': requestId},
      );
      return DownloadAuthorization.fromResponse(
        _payload(response.data),
        ownerUserId: ownerUserId,
      );
    } catch (error) {
      if (error is DownloadServiceException) rethrow;
      throw _toServiceException(error);
    }
  }

  Future<void> completeMovieDownload({
    required String requestId,
    required String ownerUserId,
    required bool completed,
    int? bytesReceived,
    String? failureReason,
  }) async {
    _ensureSameUser(ownerUserId);
    try {
      final response = await _client.functions.invoke(
        'complete-download',
        body: {
          'requestId': requestId,
          'status': completed ? 'completed' : 'failed',
          if (completed && bytesReceived != null) 'bytesReceived': bytesReceived,
          if (failureReason != null) 'failureReason': failureReason,
        },
      );
      final data = _payload(response.data);
      if (data['ok'] != true) {
        throw DownloadServiceException(
          _firstString(data, const ['error', 'message']) ??
              'PAXI could not confirm the download.',
          code: _firstString(data, const ['code']),
        );
      }
    } catch (error) {
      if (error is DownloadServiceException) rethrow;
      throw _toServiceException(error);
    }
  }

  void _ensureSameUser(String ownerUserId) {
    if (_client.auth.currentSession == null || currentUserId != ownerUserId) {
      throw const DownloadServiceException(
        'Sign back into the PAXI account that started this download to finish it.',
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

  static String? _firstString(Map<String, dynamic> data, List<String> keys) {
    for (final key in keys) {
      final value = data[key];
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }
    return null;
  }

  static DownloadServiceException _toServiceException(Object error) {
    dynamic details;
    dynamic status;
    try {
      details = (error as dynamic).details;
      status = (error as dynamic).status;
    } catch (_) {}

    final data = _payload(details);
    final message = _firstString(data, const ['error', 'message']);
    final code = _firstString(data, const ['code']);
    final statusCode = status is int ? status : null;
    final raw = error.toString().replaceFirst('FunctionException: ', '');

    return DownloadServiceException(
      message ?? raw,
      code: code,
      statusCode: statusCode,
    );
  }
}
