import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_providers.dart';
import '../../core/theme/paxi_theme.dart';
import '../../core/widgets/paxi_components.dart';
import '../catalogue/domain/trakt_title.dart';
import '../catalogue/presentation/trakt_attribution.dart';
import '../catalogue/presentation/trakt_title_card.dart';

class DiscoverPage extends ConsumerStatefulWidget {
  const DiscoverPage({super.key});

  @override
  ConsumerState<DiscoverPage> createState() => _DiscoverPageState();
}

class _DiscoverPageState extends ConsumerState<DiscoverPage> {
  final _searchController = TextEditingController();
  Timer? _debounce;
  String _query = '';
  String _filter = 'all';
  String? _genre;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    if (value.trim().isEmpty) {
      setState(() => _query = '');
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) setState(() => _query = value.trim());
    });
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(appConfigProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Explore'),
        actions: [
          IconButton(
            tooltip: 'Refresh discovery',
            onPressed: () {
              ref.invalidate(trendingMoviesProvider);
              ref.invalidate(trendingShowsProvider);
            },
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  PaxiColors.gold.withValues(alpha: 0.18),
                  PaxiColors.surface,
                  PaxiColors.background,
                ],
              ),
              border: Border.all(color: PaxiColors.gold.withValues(alpha: 0.22)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'FIND YOUR NEXT WATCH',
                  style: TextStyle(
                    color: PaxiColors.goldOnDark,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.5,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Explore',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Discover trending movies, series and stories worth watching.',
                  style: TextStyle(
                    color: PaxiColors.textSecondary,
                    fontSize: 12,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _searchController,
            onChanged: _onSearchChanged,
            onSubmitted: (value) {
              _debounce?.cancel();
              setState(() => _query = value.trim());
            },
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Search movies, anime or TV shows',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_searchController.text.isNotEmpty)
                    IconButton(
                      tooltip: 'Clear search',
                      onPressed: () {
                        _searchController.clear();
                        _debounce?.cancel();
                        setState(() => _query = '');
                      },
                      icon: const Icon(Icons.close_rounded),
                    ),
                  IconButton(
                    tooltip: 'Search',
                    onPressed: () {
                      _debounce?.cancel();
                      setState(() => _query = _searchController.text.trim());
                    },
                    icon: const Icon(Icons.arrow_forward_rounded, color: PaxiColors.goldOnDark),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 42,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                ('All genres', null),
                ('Action', 'action'),
                ('Adventure', 'adventure'),
                ('Comedy', 'comedy'),
                ('Crime', 'crime'),
                ('Drama', 'drama'),
                ('Fantasy', 'fantasy'),
                ('Horror', 'horror'),
                ('Romance', 'romance'),
                ('Sci-Fi', 'science-fiction'),
                ('Thriller', 'thriller'),
              ].map(
                (item) => Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(item.$1),
                    selected: _genre == item.$2,
                    onSelected: (_) => setState(() => _genre = item.$2),
                  ),
                ),
              ).toList(),
            ),
          ),
          const SizedBox(height: 14),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(
                value: 'all',
                label: Text('All titles'),
                icon: Icon(Icons.grid_view_rounded),
              ),
              ButtonSegment(
                value: 'movie',
                label: Text('Movies'),
                icon: Icon(Icons.movie_outlined),
              ),
              ButtonSegment(
                value: 'show',
                label: Text('Series'),
                icon: Icon(Icons.live_tv_outlined),
              ),
            ],
            selected: {_filter},
            onSelectionChanged: (selection) =>
                setState(() => _filter = selection.first),
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              selectedBackgroundColor: PaxiColors.gold.withValues(alpha: 0.18),
              selectedForegroundColor: PaxiColors.goldOnDark,
            ),
          ),
          const SizedBox(height: 22),
          if (!config.isTraktConfigured)
            const PaxiEmptyState(
              icon: Icons.movie_filter_outlined,
              title: 'Movie catalogue is not connected',
              message:
                  'The discovery catalogue is not connected yet. Add the Trakt Client ID in the app build configuration to load trending titles and search results.',
            )
          else if (_query.isEmpty)
            _DiscoverTrendingSections(genre: _genre)
          else
            _SearchResults(query: _query, filter: _filter, genre: _genre),
          if (config.isTraktConfigured) const TraktAttribution(),
        ],
      ),
    );
  }
}

class _DiscoverTrendingSections extends ConsumerWidget {
  const _DiscoverTrendingSections({this.genre});
  final String? genre;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final genreLabel = genre
        ?.split('-')
              .map(
                (part) => part.isEmpty
                    ? part
                    : '${part[0].toUpperCase()}${part.substring(1)}',
              )
              .join(' ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _TrendingDiscoverRow(
          title: genreLabel == null
              ? 'Trending Movies'
              : 'Popular $genreLabel Movies',
          items: genre == null
              ? ref.watch(trendingMoviesProvider)
              : ref.watch(popularMoviesProvider(genre)),
        ),
        const SizedBox(height: 24),
        _TrendingDiscoverRow(
          title: genreLabel == null
              ? 'Trending TV Shows'
              : 'Popular $genreLabel TV Shows',
          items: genre == null
              ? ref.watch(trendingShowsProvider)
              : ref.watch(popularShowsProvider(genre)),
        ),
      ],
    );
  }
}

class _TrendingDiscoverRow extends StatelessWidget {
  const _TrendingDiscoverRow({required this.title, required this.items});
  final String title;
  final AsyncValue<List<TraktTitle>> items;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PaxiSectionHeader(title: title),
        const SizedBox(height: 12),
        items.when(
          loading: () => const SizedBox(
            height: 220,
            child: Center(
              child: CircularProgressIndicator(color: PaxiColors.gold),
            ),
          ),
          error: (error, stack) => PaxiSurface(
            child: Text(
              error.toString(),
              style: const TextStyle(
                color: PaxiColors.textSecondary,
                fontSize: 12,
              ),
            ),
          ),
          data: (titles) => titles.isEmpty
              ? const Text(
                  'Nothing to show at the moment.',
                  style: TextStyle(
                    color: PaxiColors.textSecondary,
                    fontSize: 12,
                  ),
                )
              : SizedBox(
                  height: 246,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: titles.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (context, index) =>
                        TraktPosterCard(title: titles[index]),
                  ),
                ),
        ),
      ],
    );
  }
}

class _SearchResults extends ConsumerWidget {
  const _SearchResults({
    required this.query,
    required this.filter,
    this.genre,
  });
  final String query;
  final String filter;
  final String? genre;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final results = ref.watch(
      searchTraktTitlesProvider(
        (phrase: query, mediaType: filter, genre: genre),
      ),
    );
    return results.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(40),
        child: Center(child: CircularProgressIndicator(color: PaxiColors.gold)),
      ),
      error: (error, stack) => PaxiEmptyState(
        icon: Icons.wifi_off_rounded,
        title: 'Search is unavailable',
        message: error.toString(),
        actionLabel: 'Try again',
        onAction: () => ref.invalidate(
          searchTraktTitlesProvider(
            (phrase: query, mediaType: filter, genre: genre),
          ),
        ),
      ),
      data: (items) {
        final filtered = items;
        if (filtered.isEmpty) {
          return const PaxiEmptyState(
            icon: Icons.search_off_rounded,
            title: 'No titles found',
            message: 'Try a different movie or TV show title.',
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PaxiSectionHeader(title: 'Search results'),
            const SizedBox(height: 12),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: filtered.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 18,
                childAspectRatio: 0.62,
              ),
              itemBuilder: (context, index) =>
                  TraktGridCard(title: filtered[index]),
            ),
          ],
        );
      },
    );
  }
}
