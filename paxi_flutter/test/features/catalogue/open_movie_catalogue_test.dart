import 'package:flutter_test/flutter_test.dart';
import 'package:movieplayer/features/catalogue/data/open_movie_catalogue.dart';

void main() {
  group('Open movie catalogue', () {
    test('has only entries with attribution and licence evidence', () {
      expect(openMovieCatalogue, isNotEmpty);
      for (final movie in openMovieCatalogue) {
        expect(movie.title, isNotEmpty);
        expect(movie.attribution, isNotEmpty);
        expect(movie.licenseName, startsWith('CC BY'));
        expect(Uri.parse(movie.projectUrl).scheme, 'https');
        expect(Uri.parse(movie.licenseUrl).scheme, 'https');
      }
    });

    test('keeps each open movie separately attributed', () {
      expect(
        openMovieCatalogue.map((movie) => movie.title).toSet().length,
        openMovieCatalogue.length,
      );
    });
  });
}
