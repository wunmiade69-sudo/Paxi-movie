import 'package:flutter_test/flutter_test.dart';
import 'package:movieplayer/features/catalogue/data/movie_social_repository.dart';

void main() {
  group('MovieSocialSummary', () {
    test('parses like and comment totals with member like state', () {
      final summary = MovieSocialSummary.fromJson({
        'like_count': 12,
        'comment_count': 4,
        'liked_by_user': true,
      });

      expect(summary.likeCount, 12);
      expect(summary.commentCount, 4);
      expect(summary.likedByUser, isTrue);
    });

    test('handles numeric values returned as strings', () {
      final summary = MovieSocialSummary.fromJson({
        'like_count': '7',
        'comment_count': 2.0,
        'liked_by_user': false,
      });

      expect(summary.likeCount, 7);
      expect(summary.commentCount, 2);
      expect(summary.likedByUser, isFalse);
    });
  });

  group('MovieSocialComment', () {
    test('uses a safe display name and parses the comment date', () {
      final comment = MovieSocialComment.fromJson({
        'id': 'comment-1',
        'body': 'Great film.',
        'display_name': 'Movie Fan',
        'created_at': '2026-12-14T12:00:00Z',
        'avatar_url': 'https://cdn.example.com/avatar.png',
      });

      expect(comment.id, 'comment-1');
      expect(comment.body, 'Great film.');
      expect(comment.displayName, 'Movie Fan');
      expect(comment.createdAt, DateTime.parse('2026-12-14T12:00:00Z'));
      expect(comment.avatarUrl, 'https://cdn.example.com/avatar.png');
    });

    test('falls back for missing names and rejects insecure avatar URLs', () {
      final comment = MovieSocialComment.fromJson({
        'id': 'comment-2',
        'body': 'Nice.',
        'display_name': '  ',
        'created_at': '2026-12-14T12:00:00Z',
        'avatar_url': 'http://example.com/avatar.png',
      });

      expect(comment.displayName, 'PAXI member');
      expect(comment.avatarUrl, isNull);
    });
  });
}
