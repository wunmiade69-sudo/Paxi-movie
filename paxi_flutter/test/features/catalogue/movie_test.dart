import 'package:flutter_test/flutter_test.dart';
import 'package:movieplayer/features/catalogue/domain/movie.dart';

void main() {
  group('Movie.fromMap', () {
    test('maps the current PAXI movies table fields', () {
      final movie = Movie.fromMap({
        'id': 'movie-1',
        'title': 'Test Film',
        'slug': 'test-film',
        'description': 'Test description',
        'year': 2026,
        'duration_seconds': 5400,
        'rating': '8.5',
        'language': 'English',
        'country': 'Nigeria',
        'is_premium': false,
        'is_featured': true,
        'poster_url': 'https://cdn.example.com/poster.jpg',
        'backdrop_url': null,
        'poster_asset_id': 'poster-asset-1',
        'backdrop_asset_id': 'backdrop-asset-1',
        'download_price_kobo': 0,
        'download_currency': 'NGN',
        'preview_asset_id': 'preview-asset-1',
      });

      expect(movie.id, 'movie-1');
      expect(movie.title, 'Test Film');
      expect(movie.year, 2026);
      expect(movie.rating, 8.5);
      expect(movie.isFeatured, isTrue);
      expect(movie.posterUrl, 'https://cdn.example.com/poster.jpg');
      expect(movie.posterAssetId, 'poster-asset-1');
      expect(movie.backdropAssetId, 'backdrop-asset-1');
      expect(movie.accessLabel, 'Free');
      expect(movie.previewAssetId, 'preview-asset-1');
    });

    test('marks premium and paid-download movies as Premium', () {
      final premium = Movie.fromMap({
        'id': 'movie-2',
        'title': 'Premium Film',
        'slug': 'premium-film',
        'is_premium': true,
        'is_featured': false,
      });
      final paid = Movie.fromMap({
        'id': 'movie-3',
        'title': 'Paid Film',
        'slug': 'paid-film',
        'is_premium': false,
        'is_featured': false,
        'download_price_kobo': 150000,
      });

      expect(premium.accessLabel, 'Premium');
      expect(paid.accessLabel, 'Premium');
    });

    test('rejects non-HTTPS artwork URLs', () {
      final movie = Movie.fromMap({
        'id': 'movie-4',
        'title': 'Bad Artwork',
        'slug': 'bad-artwork',
        'is_premium': false,
        'is_featured': false,
        'poster_url': 'http://not-secure.example/poster.jpg',
      });
      expect(movie.posterUrl, isNull);
    });

    test('fails clearly when required identifiers are missing', () {
      expect(
        () => Movie.fromMap({'title': 'No ID', 'slug': 'no-id'}),
        throwsFormatException,
      );
    });
  });
}
