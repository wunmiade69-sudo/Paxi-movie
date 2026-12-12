import 'package:flutter/material.dart';

import '../../core/widgets/paxi_components.dart';

class DownloadsPage extends StatelessWidget {
  const DownloadsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Downloads')),
      body: const PaxiEmptyState(
        icon: Icons.download_for_offline_outlined,
        title: 'Your downloads live here',
        message:
            'Offline queue, pause, resume, retry and secure file handling will be added in the downloads phase. Existing download entitlements are not changed.',
      ),
    );
  }
}
