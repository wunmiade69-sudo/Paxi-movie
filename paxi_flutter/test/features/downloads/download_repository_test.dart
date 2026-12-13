import 'package:flutter_test/flutter_test.dart';
import 'package:movieplayer/features/downloads/data/download_repository.dart';

void main() {
  group('DownloadAuthorization.fromResponse', () {
    test('maps the deployed authorize-download response', () {
      final authorization = DownloadAuthorization.fromResponse(
        {
          'requestId': 'd019ccf2-abb9-4a40-8e8d-92a13a98e5b0',
          'url': 'https://cdn.example.com/paxi/movie.mp4?signature=short-lived',
          'expiresAt': '2026-12-13T08:00:00.000Z',
          'contentType': 'video/mp4',
          'contentLength': 125000,
          'filename': 'movie.mp4',
          'source': 'free',
          'passExpiresAt': null,
        },
        ownerUserId: 'e1d4e92b-27d4-4e6b-b79f-4ce9a1e4d8e0',
      );

      expect(authorization.requestId, 'd019ccf2-abb9-4a40-8e8d-92a13a98e5b0');
      expect(authorization.ownerUserId, 'e1d4e92b-27d4-4e6b-b79f-4ce9a1e4d8e0');
      expect(authorization.url, startsWith('https://'));
      expect(authorization.contentLength, 125000);
      expect(authorization.filename, 'movie.mp4');
      expect(authorization.source, 'free');
      expect(authorization.expiresAt, isNotNull);
    });

    test('rejects an insecure download URL', () {
      expect(
        () => DownloadAuthorization.fromResponse(
          {
            'requestId': 'd019ccf2-abb9-4a40-8e8d-92a13a98e5b0',
            'url': 'http://cdn.example.com/movie.mp4',
          },
          ownerUserId: 'e1d4e92b-27d4-4e6b-b79f-4ce9a1e4d8e0',
        ),
        throwsA(isA<DownloadServiceException>()),
      );
    });

    test('rejects an authorization without a request ID', () {
      expect(
        () => DownloadAuthorization.fromResponse(
          {'url': 'https://cdn.example.com/movie.mp4'},
          ownerUserId: 'e1d4e92b-27d4-4e6b-b79f-4ce9a1e4d8e0',
        ),
        throwsA(isA<DownloadServiceException>()),
      );
    });
  });
}
