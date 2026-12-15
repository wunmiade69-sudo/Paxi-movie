import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_providers.dart';
import '../../features/auth/presentation/auth_page.dart';
import '../../features/catalogue/data/movie_repository.dart';
import '../../features/catalogue/domain/movie.dart';
import '../../features/catalogue/presentation/home_page.dart';
import '../../features/catalogue/presentation/movie_details_page.dart';
import '../../features/discover/discover_page.dart';
import '../../features/downloads/downloads_page.dart';
import '../../features/profile/profile_page.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final router = buildAppRouter();
  ref.onDispose(router.dispose);
  return router;
});

GoRouter buildAppRouter() {
  return GoRouter(
    initialLocation: '/',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return PaxiNavigationShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                name: 'home',
                builder: (context, state) => const HomePage(),
                routes: [
                  GoRoute(
                    path: 'movie/:slug',
                    name: 'shared-movie',
                    builder: (context, state) => _SharedMovieRoutePage(
                      slug: state.pathParameters['slug'] ?? '',
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/discover',
                name: 'discover',
                builder: (context, state) => const DiscoverPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/downloads',
                name: 'downloads',
                builder: (context, state) => const DownloadsPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/me',
                name: 'me',
                builder: (context, state) => const ProfilePage(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

class PaxiNavigationShell extends ConsumerWidget {
  const PaxiNavigationShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(appConfigProvider);
    final startupError = ref.watch(startupErrorProvider);
    final client = ref.watch(supabaseClientProvider);
    // Watching the auth stream rebuilds the root shell immediately after
    // verification, sign-in, token refresh and sign-out.
    ref.watch(authStateChangesProvider);

    if (!config.isSupabaseConfigured ||
        startupError != null ||
        client == null) {
      return const AuthPage();
    }

    if (client.auth.currentSession == null) return const AuthPage();

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: (index) {
          navigationShell.goBranch(
            index,
            initialLocation: index == navigationShell.currentIndex,
          );
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore_rounded),
            label: 'Explore',
          ),
          NavigationDestination(
            icon: Icon(Icons.download_outlined),
            selectedIcon: Icon(Icons.download_rounded),
            label: 'Downloads',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'My Account',
          ),
        ],
      ),
    );
  }
}


class _SharedMovieRoutePage extends ConsumerStatefulWidget {
  const _SharedMovieRoutePage({required this.slug});

  final String slug;

  @override
  ConsumerState<_SharedMovieRoutePage> createState() =>
      _SharedMovieRoutePageState();
}

class _SharedMovieRoutePageState
    extends ConsumerState<_SharedMovieRoutePage> {
  late Future<Movie> _movieFuture;

  @override
  void initState() {
    super.initState();
    _movieFuture = _loadMovie();
  }

  Future<Movie> _loadMovie() async {
    final client = ref.read(supabaseClientProvider);
    if (client == null || client.auth.currentSession == null) {
      throw StateError('Sign in to open this shared PAXI Movie title.');
    }
    return MovieRepository(client).getPublishedBySlug(widget.slug);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Movie>(
      future: _movieFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
            appBar: AppBar(title: const Text('Opening movie')),
            body: const Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        if (snapshot.hasError || !snapshot.hasData) {
          return Scaffold(
            appBar: AppBar(title: const Text('Movie unavailable')),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.movie_filter_outlined, size: 44),
                    const SizedBox(height: 12),
                    const Text(
                      'This shared title could not be opened. It may have been unpublished or the link may be invalid.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () {
                        setState(() => _movieFuture = _loadMovie());
                      },
                      child: const Text('Try again'),
                    ),
                    TextButton(
                      onPressed: () => context.go('/'),
                      child: const Text('Back to PAXI Movie'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        return MovieDetailsPage(movie: snapshot.data!);
      },
    );
  }
}
