import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/paxi_theme.dart';

class TraktAttribution extends StatelessWidget {
  const TraktAttribution({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 22),
      child: Column(
        children: [
          const Text(
            'Your app uses Trakt but is not endorsed or certified by Trakt.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: PaxiColors.textTertiary,
              fontSize: 11,
              height: 1.4,
            ),
          ),
          TextButton(
            onPressed: () => launchUrl(Uri.parse('https://trakt.tv')),
            child: const Text('Movie and TV data by Trakt'),
          ),
        ],
      ),
    );
  }
}
