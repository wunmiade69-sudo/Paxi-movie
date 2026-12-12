import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_providers.dart';
import '../../core/widgets/paxi_components.dart';

class DownloadsPage extends ConsumerStatefulWidget {
  const DownloadsPage({super.key});

  @override
  ConsumerState<DownloadsPage> createState() => _DownloadsPageState();
}

class _DownloadsPageState extends ConsumerState<DownloadsPage> {
  Future<List<File>>? _downloads;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  void _refresh() {
    final repository = ref.read(downloadRepositoryProvider);
    setState(() {
      _downloads = repository?.listDownloads() ?? Future.value(const []);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Downloads'),
        actions: [
          IconButton(
            tooltip: 'Refresh downloads',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: FutureBuilder<List<File>>(
        future: _downloads,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final files = snapshot.data ?? const <File>[];
          if (files.isEmpty) {
            return const PaxiEmptyState(
              icon: Icons.download_for_offline_outlined,
              title: 'No downloads yet',
              message:
                  'Download buttons appear on published PAXI movies. Every download is checked by the signed-in account before protected media is transferred.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(18),
            itemCount: files.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final file = files[index];
              return PaxiSurface(
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.movie_outlined),
                  title: Text(_displayName(file)),
                  subtitle: const Text('Saved in PAXI app storage'),
                  trailing: const Icon(Icons.check_circle_outline),
                ),
              );
            },
          );
        },
      ),
    );
  }

  String _displayName(File file) {
    final name = file.uri.pathSegments.last;
    return name.endsWith('.mp4') ? name.substring(0, name.length - 4) : name;
  }
}
