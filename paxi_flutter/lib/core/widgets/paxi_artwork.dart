import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/paxi_theme.dart';

class PaxiArtwork extends StatelessWidget {
  const PaxiArtwork({
    required this.imageUrl,
    this.fit = BoxFit.cover,
    super.key,
  });

  final String? imageUrl;
  final BoxFit fit;

  Widget _fallback() {
    return Container(
      color: PaxiColors.cardAlt,
      alignment: Alignment.center,
      child: Container(
        width: 76,
        height: 76,
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: PaxiColors.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: PaxiColors.gold.withValues(alpha: 0.22),
          ),
        ),
        child: SvgPicture.asset(
          'assets/brand/paxi_icon.svg',
          fit: BoxFit.contain,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final uri = imageUrl == null ? null : Uri.tryParse(imageUrl!);
    final validUrl = uri != null &&
        uri.scheme == 'https' &&
        uri.host.isNotEmpty;

    return Stack(
      fit: StackFit.expand,
      children: [
        _fallback(),
        if (validUrl)
          Image.network(
            uri.toString(),
            fit: fit,
            filterQuality: FilterQuality.medium,
            loadingBuilder: (context, child, progress) {
              return progress == null ? child : const SizedBox.shrink();
            },
            errorBuilder: (context, error, stackTrace) =>
                const SizedBox.shrink(),
          ),
      ],
    );
  }
}
