import 'dart:io';

import 'package:flutter/material.dart';

import '../../../core/theme/paxi_theme.dart';
import '../data/trakt_image_cache.dart';

class TraktArtwork extends StatefulWidget {
  const TraktArtwork({
    required this.imageUrl,
    this.fit = BoxFit.cover,
    super.key,
  });

  final String? imageUrl;
  final BoxFit fit;

  @override
  State<TraktArtwork> createState() => _TraktArtworkState();
}

class _TraktArtworkState extends State<TraktArtwork> {
  Future<File?>? _imageFuture;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant TraktArtwork oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl) _load();
  }

  void _load() {
    final url = widget.imageUrl;
    _imageFuture = url == null
        ? Future.value(null)
        : TraktImageCache.instance.getImage(url);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<File?>(
      future: _imageFuture,
      builder: (context, snapshot) {
        final file = snapshot.data;
        if (file == null) return const _ArtworkPlaceholder();
        return Image.file(
          file,
          fit: widget.fit,
          errorBuilder: (_, __, ___) => const _ArtworkPlaceholder(),
        );
      },
    );
  }
}

class _ArtworkPlaceholder extends StatelessWidget {
  const _ArtworkPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: PaxiColors.cardAlt,
      alignment: Alignment.center,
      child: const Icon(
        Icons.movie_outlined,
        size: 34,
        color: PaxiColors.textTertiary,
      ),
    );
  }
}
