import 'package:flutter_test/flutter_test.dart';
import 'package:movieplayer/features/catalogue/domain/trakt_title.dart';

void main() {
  group('TraktTitle.fromApi', () {
    test('maps a movie with poster, year, rating and genres', () {
      final title = TraktTitle.fromApi({
        'title': 'Example Movie',
        'year': 2026,
        'overview': 'A sample movie description.',
        'rating': 8.4,
        'runtime': 112,
        'genres': ['drama', 'thriller'],
        'ids': {'trakt': 123, 'imdb': 'tt1234567'},
        'images': {
          'poster': ['walter.trakt.tv/images/movies/123/poster.jpg'],
          'fanart': ['https://walter.trakt.tv/images/movies/123/fanart.jpg'],
        },
      }, mediaType: 'movie');

      expect(title.id, 'movie_123');
      expect(title.title, 'Example Movie');
      expect(title.mediaLabel, 'MOVIE');
      expect(title.year, 2026);
      expect(title.rating, 8.4);
      expect(title.runtimeMinutes, 112);
      expect(title.genres, ['drama', 'thriller']);
      expect(
        title.posterUrl,
        'https://walter.trakt.tv/images/movies/123/poster.jpg',
      );
      expect(
        title.backdropUrl,
        'https://walter.trakt.tv/images/movies/123/fanart.jpg',
      );
      expect(title.imdbId, 'tt1234567');
    });

    test('maps a TV show and supports protocol-relative artwork URLs', () {
      final title = TraktTitle.fromApi({
        'title': 'Example Series',
        'ids': {'trakt': 456},
        'images': {
          'poster': ['//walter.trakt.tv/images/shows/456/poster.jpg'],
        },
      }, mediaType: 'show');

      expect(title.isShow, isTrue);
      expect(title.mediaLabel, 'TV SHOW');
      expect(
        title.posterUrl,
        'https://walter.trakt.tv/images/shows/456/poster.jpg',
      );
    });

    test(
      'keeps the movie and TV media type distinct for the selected filter',
      () {
        final movie = TraktTitle.fromApi({
          'title': 'The Matrix',
          'ids': {'trakt': 1},
        }, mediaType: 'movie');
        final show = TraktTitle.fromApi({
          'title': 'The Office',
          'ids': {'trakt': 2},
        }, mediaType: 'show');

        expect(movie.mediaType, 'movie');
        expect(show.mediaType, 'show');
        expect(movie.id, isNot(show.id));
      },
    );

    test('rejects records without a Trakt identifier', () {
      expect(
        () => TraktTitle.fromApi({
          'title': 'No ID',
          'ids': {},
        }, mediaType: 'movie'),
        throwsFormatException,
      );
    });

    test('does not accept insecure artwork links', () {
      final title = TraktTitle.fromApi({
        'title': 'Unsafe Artwork',
        'ids': {'trakt': 789},
        'images': {
          'poster': ['http://example.com/poster.jpg'],
        },
      }, mediaType: 'movie');
      expect(title.posterUrl, isNull);
    });
  });
}
