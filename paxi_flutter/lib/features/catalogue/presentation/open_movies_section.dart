import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/paxi_theme.dart';
import '../../../core/widgets/paxi_components.dart';
import '../data/open_movie_catalogue.dart';
import '../domain/open_movie.dart';

class OpenMoviesSection extends StatelessWidget {
  const OpenMoviesSection({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const PaxiSectionHeader(title: 'Free to Watch · Open Movies'),
        const SizedBox(height: 6),
        const Text(
          'A hand-picked collection of freely licensed films. Watch each title at its official source and keep its original credits.',
          style: TextStyle(
            color: PaxiColors.textSecondary,
            fontSize: 12,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 260,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: openMovieCatalogue.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) =>
                _OpenMovieCard(movie: openMovieCatalogue[index]),
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Open-film creators are not PAXI sponsors or endorsers. Sponsored Picks will be labelled separately when a real sponsor is confirmed.',
          style: TextStyle(
            color: PaxiColors.textTertiary,
            fontSize: 10,
            height: 1.4,
          ),
        ),
      ],
    );
  }
}

class _OpenMovieCard extends StatelessWidget {
  const _OpenMovieCard({required this.movie});

  final OpenMovie movie;

  Future<void> _openSource(BuildContext context, String value) async {
    final uri = Uri.tryParse(value);
    if (uri == null ||
        !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This link could not be opened. Try again later.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 238,
      child: PaxiSurface(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.local_movies_outlined,
                  color: PaxiColors.goldOnDark,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    movie.licenseName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: PaxiColors.goldOnDark,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              movie.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              '${movie.year}  ·  ${movie.runtimeMinutes} min',
              style: const TextStyle(
                color: PaxiColors.textSecondary,
                fontSize: 11,
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: Text(
                movie.description,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: PaxiColors.textSecondary,
                  fontSize: 11,
                  height: 1.4,
                ),
              ),
            ),
            Text(
              movie.attribution,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: PaxiColors.textTertiary,
                fontSize: 9,
                height: 1.25,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _openSource(context, movie.projectUrl),
                    child: const Text(
                      'Watch at source',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'View licence',
                  onPressed: () => _openSource(context, movie.licenseUrl),
                  icon: const Icon(Icons.info_outline_rounded, size: 19),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
