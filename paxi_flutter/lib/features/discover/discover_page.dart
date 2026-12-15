import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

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
    setState(() {});

    if (value.trim().isEmpty) {
      setState(() => _query = '');
      return;
    }

    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) setState(() => _query = value.trim());
    });
  }

  void _submitSearch(String value) {
    _debounce?.cancel();
    setState(() => _query = value.trim());
    FocusScope.of(context).unfocus();
  }

  void _clearSearch() {
    _debounce?.cancel();
    _searchController.clear();
    setState(() => _query = '');
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(appConfigProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Explore')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 30),
          children: [
            const _ExploreIntro(),
            const SizedBox(height: 18),
            PaxiSurface(
              padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'FIND YOUR NEXT WATCH',
                    style: TextStyle(
                      color: PaxiColors.textSecondary,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.3,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _searchController,
                    onChanged: _onSearchChanged,
                    onSubmitted: _submitSearch,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: 'Search movies or TV shows',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _searchController.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              onPressed: _clearSearch,
                              icon: const Icon(Icons.close_rounded),
                            ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            PaxiSectionHeader(
              title: 'Browse by genre',
              actionLabel: _genre == null ? null : 'Clear',
              onAction: _genre == null
                  ? null
                  : () => setState(() => _genre = null),
            ),
            const SizedBox(height: 10),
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
                ].map((item) {
                  final selected = _genre == item.$2;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(item.$1),
                      selected: selected,
                      onSelected: (_) => setState(() => _genre = item.$2),
                      showCheckmark: false,
                      backgroundColor: PaxiColors.card,
                      selectedColor: PaxiColors.gold.withValues(alpha: 0.18),
                      side: BorderSide(
                        color: selected ? PaxiColors.gold : PaxiColors.border,
                      ),
                      labelStyle: TextStyle(
                        color: selected
                            ? PaxiColors.goldOnDark
                            : PaxiColors.textSecondary,
                        fontSize: 12,
                        fontWeight:
                            selected ? FontWeight.w800 : FontWeight.w600,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'SEARCH TYPE',
                    style: TextStyle(
                      color: PaxiColors.textSecondary,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
                if (_query.isNotEmpty)
                  Text(
                    'Results for “$_query”',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: PaxiColors.textTertiary,
                      fontSize: 11,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'all', label: Text('All')),
                  ButtonSegment(value: 'movie', label: Text('Movies')),
                  ButtonSegment(value: 'show', label: Text('TV Shows')),
                ],
                selected: {_filter},
                onSelectionChanged: (selection) =>
                    setState(() => _filter = selection.first),
                showSelectedIcon: false,
              ),
            ),
            const SizedBox(height: 24),
            if (!config.isTraktConfigured)
              PaxiEmptyState(
                icon: Icons.movie_filter_outlined,
                title: 'Catalogue connection needed',
                message:
                    'Connect the Trakt catalogue to load real movie and TV metadata. Add the production TRAKT_CLIENT_ID to the app build configuration. Trakt discovery listings are not playable video files.',
                actionLabel: 'Trakt developer setup',
                onAction: () => launchUrl(
                  Uri.parse('https://developer.trakt.tv/docs/create-an-app'),
                  mode: LaunchMode.externalApplication,
                ),
              )
            else if (_query.isEmpty)
              _DiscoverTrendingSections(genre: _genre)
            else
              _SearchResults(query: _query, filter: _filter, genre: _genre),
            if (config.isTraktConfigured) const TraktAttribution(),
          ],
        ),
      ),
    );
  }
}

class _ExploreIntro extends StatelessWidget {
  const _ExploreIntro();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF392B16), Color(0xFF201B18), PaxiColors.card],
        ),
        border: Border.all(color: PaxiColors.gold.withValues(alpha: 0.24)),
      ),
      child: Stack(
        children: [
          const Positioned(
            right: -6,
            bottom: -20,
            child: Icon(
              Icons.movie_creation_outlined,
              size: 112,
              color: Color(0x20E8C158),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const PaxiStatusChip(
                label: 'DISCOVER SOMETHING NEW',
                icon: Icons.auto_awesome_rounded,
              ),
              const SizedBox(height: 15),
              Text(
                'Your next favourite\nwatch starts here.',
                style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                  fontSize: 27,
                  height: 1.12,
                ),
              ),
              const SizedBox(height: 9),
              const Text(
                'Explore trending movies, popular series and stories across every mood.',
                style: TextStyle(
                  color: PaxiColors.textSecondary,
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
            ],
          ),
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

    final moviesProvider = genre == null
        ? trendingMoviesProvider
        : popularMoviesProvider(genre);
    final showsProvider = genre == null
        ? trendingShowsProvider
        : popularShowsProvider(genre);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _TrendingDiscoverRow(
          title: genreLabel == null
              ? 'Trending Movies'
              : 'Popular $genreLabel Movies',
          items: ref.watch(moviesProvider),
          onRetry: () => ref.invalidate(moviesProvider),
        ),
        const SizedBox(height: 26),
        _TrendingDiscoverRow(
          title: genreLabel == null
              ? 'Trending TV Shows'
              : 'Popular $genreLabel TV Shows',
          items: ref.watch(showsProvider),
          onRetry: () => ref.invalidate(showsProvider),
        ),
      ],
    );
  }
}

class _TrendingDiscoverRow extends StatelessWidget {
  const _TrendingDiscoverRow({
    required this.title,
    required this.items,
    required this.onRetry,
  });

  final String title;
  final AsyncValue<List<TraktTitle>> items;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PaxiSectionHeader(title: title),
        const SizedBox(height: 12),
        items.when(
          loading: () => const SizedBox(
            height: 246,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(color: PaxiColors.gold),
                  SizedBox(height: 12),
                  Text(
                    'Loading titles…',
                    style: TextStyle(
                      color: PaxiColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
          error: (error, stack) => PaxiSurface(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                const Icon(
                  Icons.cloud_off_outlined,
                  color: PaxiColors.textTertiary,
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'This section could not load. Check your connection and try again.',
                    style: TextStyle(
                      color: PaxiColors.textSecondary,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Retry loading titles',
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
          ),
          data: (titles) => titles.isEmpty
              ? const PaxiSurface(
                  padding: EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Icon(
                        Icons.movie_filter_outlined,
                        color: PaxiColors.textTertiary,
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Nothing to show here right now. Try another genre later.',
                          style: TextStyle(
                            color: PaxiColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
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
    final request = (phrase: query, mediaType: filter, genre: genre);
    final results = ref.watch(searchTraktTitlesProvider(request));

    return results.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 42),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: PaxiColors.gold),
              SizedBox(height: 12),
              Text(
                'Searching the catalogue…',
                style: TextStyle(
                  color: PaxiColors.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
      error: (error, stack) => PaxiEmptyState(
        icon: Icons.wifi_off_rounded,
        title: 'Search is unavailable',
        message:
            'PAXI could not retrieve these results. Check your connection and try again.',
        actionLabel: 'Try again',
        onAction: () => ref.invalidate(searchTraktTitlesProvider(request)),
      ),
      data: (items) {
        if (items.isEmpty) {
          return const PaxiEmptyState(
            icon: Icons.search_off_rounded,
            title: 'No titles found',
            message: 'Try a different title or remove one of the filters.',
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Search results',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                Text(
                  '${items.length} found',
                  style: const TextStyle(
                    color: PaxiColors.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 960
                    ? 5
                    : constraints.maxWidth >= 720
                    ? 4
                    : constraints.maxWidth >= 520
                    ? 3
                    : 2;

                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: items.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 18,
                    childAspectRatio: 0.62,
                  ),
                  itemBuilder: (context, index) =>
                      TraktGridCard(title: items[index]),
                );
              },
            ),
          ],
        );
      },
    );
  }
}
