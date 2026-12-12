import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_providers.dart';
import '../domain/movie.dart';
import 'movie_repository.dart';

final movieRepositoryProvider = Provider<MovieRepository?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return null;
  return MovieRepository(client);
});

final latestPublishedMoviesProvider = FutureProvider<List<Movie>>((ref) async {
  final repository = ref.watch(movieRepositoryProvider);
  if (repository == null) {
    throw StateError('PAXI backend is not configured on this build.');
  }
  return repository.getLatestPublished();
});
