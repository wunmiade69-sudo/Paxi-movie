import 'package:flutter_test/flutter_test.dart';
import 'package:movieplayer/core/routing/paxi_movie_links.dart';

void main() {
  group('buildPaxiMovieShareUri', () {
    test('creates a link that matches the shared movie route', () {
      final uri = buildPaxiMovieShareUri('spirited-away');

      expect(uri.scheme, 'paxi');
      expect(uri.host, 'open');
      expect(uri.path, '/movie/spirited-away');
    });

    test('encodes a slug as a single path segment', () {
      final uri = buildPaxiMovieShareUri('my movie');

      expect(uri.pathSegments, <String>['movie', 'my movie']);
      expect(uri.toString(), 'paxi://open/movie/my%20movie');
    });

    test('rejects an empty slug', () {
      expect(
        () => buildPaxiMovieShareUri('   '),
        throwsArgumentError,
      );
    });
  });
}
