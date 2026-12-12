import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Trakt requires artwork to be cached by the consuming app; hotlinking its
/// image CDN is not permitted. This stores downloaded artwork on the device.
class TraktImageCache {
  TraktImageCache._();

  static final TraktImageCache instance = TraktImageCache._();
  final HttpClient _httpClient = HttpClient();
  final Map<String, Future<File?>> _pending = {};

  Future<File?> getImage(String imageUrl) {
    final uri = Uri.tryParse(imageUrl);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      return Future.value(null);
    }
    final existing = _pending[imageUrl];
    if (existing != null) return existing;
    final task = _download(uri).whenComplete(() {
      _pending.remove(imageUrl);
    });
    _pending[imageUrl] = task;
    return task;
  }

  Future<File?> _download(Uri uri) async {
    try {
      final support = await getApplicationSupportDirectory();
      final directory = Directory('${support.path}/trakt_artwork');
      if (!await directory.exists()) await directory.create(recursive: true);
      final file = File(
        '${directory.path}/${_stableHash(uri.toString())}.image',
      );
      if (await file.exists() && await file.length() > 0) return file;

      final request = await _httpClient
          .getUrl(uri)
          .timeout(const Duration(seconds: 15));
      final response = await request.close().timeout(
        const Duration(seconds: 20),
      );
      final mimeType = response.headers.contentType?.mimeType ?? '';
      if (response.statusCode != HttpStatus.ok ||
          !mimeType.startsWith('image/') ||
          (response.contentLength > 0 &&
              response.contentLength > 12 * 1024 * 1024)) {
        return null;
      }
      final bytes = await response.fold<List<int>>(
        <int>[],
        (buffer, chunk) => buffer..addAll(chunk),
      );
      if (bytes.isEmpty || bytes.length > 12 * 1024 * 1024) return null;
      await file.writeAsBytes(bytes, flush: true);
      return file;
    } on Object {
      return null;
    }
  }

  Future<void> clearCache() async {
    final support = await getApplicationSupportDirectory();
    final directory = Directory('${support.path}/trakt_artwork');
    if (await directory.exists()) await directory.delete(recursive: true);
    _pending.clear();
  }

  String _stableHash(String value) {
    var hash = 0x811c9dc5;
    for (final byte in utf8.encode(value)) {
      hash ^= byte;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash.toRadixString(16);
  }
}
