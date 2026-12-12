import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../catalogue/domain/movie.dart';

class DownloadProgress {
  const DownloadProgress({required this.receivedBytes, this.totalBytes});

  final int receivedBytes;
  final int? totalBytes;

  double? get fraction {
    final total = totalBytes;
    if (total == null || total <= 0) return null;
    return receivedBytes / total;
  }
}

class DownloadRepository {
  const DownloadRepository(this._client);

  final SupabaseClient _client;

  Future<File> downloadMovie(
    Movie movie, {
    void Function(DownloadProgress progress)? onProgress,
  }) async {
    final session = _client.auth.currentSession;
    if (session == null) {
      throw StateError('Sign in before downloading a movie.');
    }
    if (!movie.hasDownloadAsset) {
      throw StateError('This movie is not currently available for download.');
    }

    final authorization = await _client.functions.invoke(
      'authorize-download',
      body: {'movieId': movie.id},
    );
    final data = _asMap(authorization.data);
    final url = _findString(data, const [
      'downloadUrl',
      'signedUrl',
      'url',
      'download_url',
      'signed_url',
    ]);
    if (url == null) {
      throw StateError(
        _findString(data, const ['message', 'error']) ??
            'PAXI could not authorize this download.',
      );
    }

    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      throw StateError('The download service returned an invalid media URL.');
    }

    final directory = await getApplicationDocumentsDirectory();
    final downloadsDirectory = Directory('${directory.path}/paxi-downloads');
    await downloadsDirectory.create(recursive: true);
    final safeName = _safeFilename(movie.slug);
    final partial = File('${downloadsDirectory.path}/$safeName.partial');
    final destination = File('${downloadsDirectory.path}/$safeName.mp4');

    final request = await HttpClient().getUrl(uri);
    request.followRedirects = false;
    final response = await request.close();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpException(
        'Protected media request failed (${response.statusCode}).',
        uri: uri,
      );
    }

    final sink = partial.openWrite();
    var received = 0;
    try {
      await for (final chunk in response) {
        sink.add(chunk);
        received += chunk.length;
        onProgress?.call(
          DownloadProgress(
            receivedBytes: received,
            totalBytes: response.contentLength > 0
                ? response.contentLength
                : null,
          ),
        );
      }
      await sink.flush();
    } finally {
      await sink.close();
    }
    await partial.rename(destination.path);
    return destination;
  }

  Future<List<File>> listDownloads() async {
    final directory = await getApplicationDocumentsDirectory();
    final downloadsDirectory = Directory('${directory.path}/paxi-downloads');
    if (!await downloadsDirectory.exists()) return const [];
    return downloadsDirectory
        .list()
        .where((entity) => entity is File && entity.path.endsWith('.mp4'))
        .cast<File>()
        .toList();
  }

  static Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    if (value is String) {
      final decoded = jsonDecode(value);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    }
    return const {};
  }

  static String? _findString(Map<String, dynamic> data, List<String> keys) {
    for (final key in keys) {
      final value = data[key];
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }
    final nested = data['data'];
    if (nested is Map) {
      return _findString(Map<String, dynamic>.from(nested), keys);
    }
    return null;
  }

  static String _safeFilename(String value) {
    final sanitized = value.replaceAll(RegExp(r'[^a-zA-Z0-9._-]+'), '_');
    return sanitized.isEmpty ? 'paxi-movie' : sanitized;
  }
}
