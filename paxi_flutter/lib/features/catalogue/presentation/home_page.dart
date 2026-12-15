import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/app_providers.dart';
import '../../../core/theme/paxi_theme.dart';
import '../../../core/widgets/paxi_components.dart';
import '../data/catalogue_providers.dart';
import '../domain/movie.dart';
import 'movie_details_page.dart';
import '../domain/trakt_title.dart';
import 'trakt_attribution.dart';
import 'trakt_title_card.dart';
import '../../local_videos/local_videos_page.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(appConfigProvider);
    final client = ref.watch(supabaseClientProvider);
    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? 'Good morning'
        : hour < 17
        ? 'Good afternoon'
        : 'Good evening';

    return Scaffold(
      appBar: AppBar(
        title: const PaxiBrandLockup(iconSize: 34),
        actions: [
          IconButton(
            tooltip: 'Open local videos',
            onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute(builder: (_) => const LocalVideosPage()),
            ),
            icon: const Icon(Icons.video_library_outlined),
          ),
          IconButton(
            tooltip: 'Search movies and TV shows',
            onPressed: () => context.go('/discover'),
            icon: const Icon(Icons.search_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
          children: [
            Text(
              greeting,
              style: const TextStyle(
                color: PaxiColors.textSecondary,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 7),
            const _WelcomePanel(),
            if (!config.isTraktConfigured)
              const _TraktConnectionNotice()
            else ...[
              _TrendingSection(
                title: 'Trending Movies',
                titles: ref.watch(trendingMoviesProvider),
                emptyMessage: 'No trending movies are available right now.',
              ),
              const SizedBox(height: 26),
              _TrendingSection(
                title: 'Trending TV Shows',
                titles: ref.watch(trendingShowsProvider),
                emptyMessage: 'No trending TV shows are available right now.',
              ),
              const SizedBox(height: 24),
              _TrendingSection(
                title: 'Popular Movies',
                titles: ref.watch(popularMoviesProvider(null)),
                emptyMessage: 'No popular movies are available right now.',
              ),
              const SizedBox(height: 24),
              _TrendingSection(
                title: 'Popular TV Shows',
                titles: ref.watch(popularShowsProvider(null)),
                emptyMessage: 'No popular TV shows are available right now.',
              ),
              const SizedBox(height: 24),
              _TrendingSection(
                title: 'Recently Released',
                titles: ref.watch(recentMovieReleasesProvider),
                emptyMessage: 'No recent movie releases are available right now.',
              ),
              const SizedBox(height: 22),
            ],
            if (client != null) ...[
              PaxiSectionHeader(
                title: 'Recently Added to PAXI',
                actionLabel: 'See all',
                onAction: () => context.go('/discover'),
              ),
              const SizedBox(height: 12),
              const _LatestMoviesSection(),
              const SizedBox(height: 10),
            ],
            if (config.isTraktConfigured) const TraktAttribution(),
          ],
        ),
      ),
    );
  }
}

class _WelcomePanel extends StatelessWidget {
  const _WelcomePanel();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF332816), Color(0xFF171619), PaxiColors.card],
        ),
        border: Border.all(color: PaxiColors.gold.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'PAXI MOVIE',
            style: TextStyle(
              color: PaxiColors.goldOnDark,
              fontSize: 11,
              letterSpacing: 2.2,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Find your next\nfavourite watch.',
            style: Theme.of(
              context,
            ).textTheme.headlineLarge?.copyWith(fontSize: 29),
          ),
          const SizedBox(height: 10),
          const Text(
            'Explore movies, TV shows and fresh stories picked for your next movie night.',
            style: TextStyle(
              color: PaxiColors.textSecondary,
              fontSize: 13,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => context.go('/discover'),
            icon: const Icon(Icons.explore_outlined),
            label: const Text('Explore titles'),
          ),
        ],
      ),
    );
  }
}

class _TraktConnectionNotice extends StatelessWidget {
  const _TraktConnectionNotice();

  @override
  Widget build(BuildContext context) {
    return PaxiSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.movie_filter_outlined, color: PaxiColors.goldOnDark),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Connect the movie catalogue',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          const Text(
            'Add a free Trakt Client ID to load trending movies, popular TV shows and title search. The PAXI library stays separate from discovery results.',
            style: TextStyle(
              color: PaxiColors.textSecondary,
              fontSize: 12,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => launchUrl(
              Uri.parse('https://developer.trakt.tv/docs/create-an-app'),
            ),
            icon: const Icon(Icons.open_in_new_rounded, size: 17),
            label: const Text('Get a Trakt API Client ID'),
          ),
        ],
      ),
    );
  }
}

class _TrendingSection extends StatelessWidget {
  const _TrendingSection({
    required this.title,
    required this.titles,
    required this.emptyMessage,
  });

  final String title;
  final AsyncValue<List<TraktTitle>> titles;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PaxiSectionHeader(
          title: title,
          actionLabel: 'Explore',
          onAction: () => context.go('/discover'),
        ),
        const SizedBox(height: 12),
        titles.when(
          loading: () => const SizedBox(
            height: 220,
            child: Center(
              child: CircularProgressIndicator(color: PaxiColors.gold),
            ),
          ),
          error: (error, stack) => PaxiSurface(
            child: Row(
              children: [
                const Icon(
                  Icons.wifi_off_rounded,
                  color: PaxiColors.textTertiary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    error.toString(),
                    style: const TextStyle(
                      color: PaxiColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
          data: (items) => items.isEmpty
              ? Text(
                  emptyMessage,
                  style: const TextStyle(
                    color: PaxiColors.textSecondary,
                    fontSize: 12,
                  ),
                )
              : SizedBox(
                  height: 246,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (context, index) =>
                        TraktPosterCard(title: items[index]),
                  ),
                ),
        ),
      ],
    );
  }
}

class _LatestMoviesSection extends ConsumerWidget {
  const _LatestMoviesSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final movies = ref.watch(latestPublishedMoviesProvider);
    return movies.when(
      loading: () => const SizedBox(
        height: 170,
        child: Center(child: CircularProgressIndicator(color: PaxiColors.gold)),
      ),
      error: (error, stack) => PaxiSurface(
        child: Row(
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              color: PaxiColors.textTertiary,
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'PAXI library could not load. Check your connection and try again later.',
                style: TextStyle(color: PaxiColors.textSecondary, fontSize: 12),
              ),
            ),
            IconButton(
              tooltip: 'Retry',
              onPressed: () => ref.invalidate(latestPublishedMoviesProvider),
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
      ),
      data: (items) {
        if (items.isEmpty) {
          return const Text(
            'Newly published PAXI movies will appear here.',
            style: TextStyle(color: PaxiColors.textSecondary, fontSize: 12),
          );
        }
        return SizedBox(
          height: 246,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) =>
                _PaxiMoviePosterCard(movie: items[index]),
          ),
        );
      },
    );
  }
}

class _PaxiMoviePosterCard extends ConsumerWidget {
  const _PaxiMoviePosterCard({required this.movie});
  final Movie movie;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SizedBox(
      width: 142,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.of(context).push<void>(
          MaterialPageRoute(builder: (_) => MovieDetailsPage(movie: movie)),
        ),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Container(
                    color: PaxiColors.cardAlt,
                    child: const Icon(
                      Icons.movie_outlined,
                      size: 36,
                      color: PaxiColors.textTertiary,
                    ),
                  ),
                  if (movie.posterUrl != null)
                    Image.network(
                      movie.posterUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
                  Positioned(
                    left: 8,
                    top: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.78),
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: Text(
                        movie.accessLabel.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            movie.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          if (movie.year != null)
            Text(
              '${movie.year}',
              style: const TextStyle(
                color: PaxiColors.textSecondary,
                fontSize: 11,
              ),
            ),
          if (movie.hasDownloadAsset)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _download(context, ref),
                icon: const Icon(Icons.download_outlined, size: 17),
                label: const Text('Download'),
              ),
            ),
        ],
      ),
      ),
    );
  }

  Future<void> _download(BuildContext context, WidgetRef ref) async {
    final manager = ref.read(paxiDownloadManagerProvider);
    _showMessage(context, 'Preparing ${movie.title} for background download…');
    try {
      await manager.startDownload(movie);
      if (context.mounted) {
        _showMessage(
          context,
          'Download added. Follow its progress in PAXI Downloads.',
        );
      }
    } catch (error) {
      if (context.mounted) {
        _showMessage(
          context,
          error.toString().replaceFirst('Exception: ', ''),
        );
      }
    }
  }

  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}
