import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_providers.dart';
import '../../../core/theme/paxi_theme.dart';
import '../data/movie_repository.dart';
import '../domain/trakt_title.dart';
import 'movie_details_page.dart';
import 'trakt_artwork.dart';

void showTraktTitleDetails(BuildContext context, TraktTitle title) {
  Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (context) => Scaffold(
        appBar: AppBar(title: Text(title.title)),
        body: _TraktTitleDetails(title: title),
      ),
    ),
  );
}

class TraktPosterCard extends StatelessWidget {
  const TraktPosterCard({required this.title, super.key});

  final TraktTitle title;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 142,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => showTraktTitleDetails(context, title),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    TraktArtwork(imageUrl: title.posterUrl),
                    Positioned(
                      left: 8,
                      top: 8,
                      child: _TypePill(label: title.mediaLabel),
                    ),
                    if (title.rating != null)
                      Positioned(
                        right: 8,
                        top: 8,
                        child: _RatingPill(rating: title.rating!),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              title.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
            if (title.year != null)
              Text(
                '${title.year}',
                style: const TextStyle(
                  color: PaxiColors.textSecondary,
                  fontSize: 11,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class TraktGridCard extends StatelessWidget {
  const TraktGridCard({required this.title, super.key});

  final TraktTitle title;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => showTraktTitleDetails(context, title),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  TraktArtwork(imageUrl: title.posterUrl),
                  Positioned(
                    left: 8,
                    top: 8,
                    child: _TypePill(label: title.mediaLabel),
                  ),
                  if (title.rating != null)
                    Positioned(
                      right: 8,
                      top: 8,
                      child: _RatingPill(rating: title.rating!),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            title.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          if (title.year != null)
            Text(
              '${title.year}',
              style: const TextStyle(
                color: PaxiColors.textSecondary,
                fontSize: 11,
              ),
            ),
        ],
      ),
    );
  }
}

class _TraktTitleDetails extends ConsumerStatefulWidget {
  const _TraktTitleDetails({required this.title});

  final TraktTitle title;

  @override
  ConsumerState<_TraktTitleDetails> createState() => _TraktTitleDetailsState();
}

class _TraktTitleDetailsState extends ConsumerState<_TraktTitleDetails> {
  bool _openingPaxiTitle = false;

  Future<void> _openPaxiTitle() async {
    if (_openingPaxiTitle) return;
    if (widget.title.isShow) {
      _showMessage('PAXI episode playback is not available for this catalogue item yet.');
      return;
    }

    final client = ref.read(supabaseClientProvider);
    if (client == null) {
      _showMessage('Connect and sign in to your PAXI account to check availability.');
      return;
    }

    setState(() => _openingPaxiTitle = true);
    try {
      final matches = await MovieRepository(client).searchPublished(
        widget.title.title,
        limit: 30,
      );
      final normalizedTitle = widget.title.title.trim().toLowerCase();
      final exactMatches = matches.where((movie) {
        final titleMatches = movie.title.trim().toLowerCase() == normalizedTitle;
        final yearMatches = widget.title.year == null ||
            movie.year == widget.title.year;
        return titleMatches && yearMatches;
      }).toList(growable: false);

      if (!mounted) return;
      if (exactMatches.isEmpty) {
        _showMessage(
          'This title is in the Trakt discovery catalogue but is not yet published in PAXI with a matching year. Preview and download are unavailable until an authorised PAXI asset is published.',
        );
        return;
      }
      if (exactMatches.length > 1) {
        _showMessage(
          'More than one PAXI title matches this listing. Open the PAXI catalogue to choose the correct edition.',
        );
        return;
      }

      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => MovieDetailsPage(movie: exactMatches.single),
        ),
      );
    } catch (error) {
      if (mounted) {
        _showMessage(
          'Could not check PAXI availability: ${error.toString().replaceFirst('Exception: ', '')}',
        );
      }
    } finally {
      if (mounted) setState(() => _openingPaxiTitle = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.title;
    final details = <String>[
      if (title.year != null) '${title.year}',
      if (title.runtimeMinutes != null) '${title.runtimeMinutes} min',
      if (title.rating != null) '★ ${title.rating!.toStringAsFixed(1)}',
    ];
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: PaxiColors.textTertiary,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 18),
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: TraktArtwork(
                  imageUrl: title.backdropUrl ?? title.posterUrl,
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              title.title,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _TypePill(label: title.mediaLabel),
                ...details.map((detail) => _DetailPill(label: detail)),
              ],
            ),
            if (title.genres.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                title.genres.take(4).join('  •  '),
                style: const TextStyle(color: PaxiColors.goldOnDark),
              ),
            ],
            if (title.overview != null) ...[
              const SizedBox(height: 16),
              Text(
                title.overview!,
                style: const TextStyle(
                  color: PaxiColors.textSecondary,
                  height: 1.5,
                ),
              ),
            ],
            const SizedBox(height: 18),
            const Text(
              'Catalogue information',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 5),
            const Text(
              'Trakt supplies discovery metadata, not a playable movie file. PAXI checks its own published catalogue and verifies your access before showing playback or download options.',
              style: TextStyle(
                color: PaxiColors.textSecondary,
                fontSize: 12,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Preview and download are enabled only after a matching PAXI title has an authorised media asset. Trakt discovery results do not contain playable video files.',
              style: TextStyle(
                color: PaxiColors.textSecondary,
                fontSize: 12,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: null,
                  icon: const Icon(Icons.visibility_outlined),
                  label: const Text('Preview unavailable'),
                ),
                OutlinedButton.icon(
                  onPressed: null,
                  icon: const Icon(Icons.download_outlined),
                  label: const Text('Download unavailable'),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _openingPaxiTitle ? null : _openPaxiTitle,
                icon: _openingPaxiTitle
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.play_circle_outline_rounded),
                label: Text(
                  _openingPaxiTitle
                      ? 'Checking PAXI availability…'
                      : 'Check PAXI watch, preview and download',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TypePill extends StatelessWidget {
  const _TypePill({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) => _Pill(
    label: label,
    foreground: PaxiColors.goldOnDark,
    background: Colors.black.withValues(alpha: 0.78),
  );
}

class _RatingPill extends StatelessWidget {
  const _RatingPill({required this.rating});
  final double rating;

  @override
  Widget build(BuildContext context) => _Pill(
    label: '★ ${rating.toStringAsFixed(1)}',
    foreground: Colors.white,
    background: Colors.black.withValues(alpha: 0.78),
  );
}

class _DetailPill extends StatelessWidget {
  const _DetailPill({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) => _Pill(
    label: label,
    foreground: PaxiColors.textPrimary,
    background: PaxiColors.cardAlt,
  );
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.foreground,
    required this.background,
  });
  final String label;
  final Color foreground;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: foreground,
          fontSize: 9,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
