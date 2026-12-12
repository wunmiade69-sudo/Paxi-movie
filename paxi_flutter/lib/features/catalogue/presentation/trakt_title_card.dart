import 'package:flutter/material.dart';

import '../../../core/theme/paxi_theme.dart';
import '../domain/trakt_title.dart';
import 'trakt_artwork.dart';

void showTraktTitleDetails(BuildContext context, TraktTitle title) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: PaxiColors.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => _TraktTitleDetails(title: title),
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

class _TraktTitleDetails extends StatelessWidget {
  const _TraktTitleDetails({required this.title});

  final TraktTitle title;

  @override
  Widget build(BuildContext context) {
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
              'This title is shown for discovery. Watch Now and downloads are available only when the title has been published in the PAXI library.',
              style: TextStyle(
                color: PaxiColors.textSecondary,
                fontSize: 12,
                height: 1.45,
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
