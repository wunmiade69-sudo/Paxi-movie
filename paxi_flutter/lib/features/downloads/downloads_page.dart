import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_providers.dart';
import '../../core/theme/paxi_theme.dart';
import '../../core/widgets/paxi_components.dart';
import '../catalogue/presentation/movie_details_page.dart';
import 'data/paxi_download_manager.dart';

class DownloadsPage extends StatelessWidget {
  const DownloadsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('My videos'),
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.download_rounded), text: 'Downloads'),
              Tab(icon: Icon(Icons.folder_open_rounded), text: 'On device'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [_DownloadsTab(), _LocalVideosTab()],
        ),
      ),
    );
  }
}

class _DownloadsTab extends ConsumerWidget {
  const _DownloadsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final manager = ref.watch(paxiDownloadManagerProvider);
    final downloads = ref.watch(paxiDownloadsProvider);

    return Scaffold(
      body: downloads.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: PaxiColors.gold),
        ),
        error: (error, stack) => PaxiEmptyState(
          icon: Icons.cloud_off_outlined,
          title: 'Downloads are unavailable',
          message: error.toString(),
          actionLabel: 'Try again',
          onAction: () => ref.invalidate(paxiDownloadsProvider),
        ),
        data: (items) {
          if (!manager.isInitialized) {
            return PaxiEmptyState(
              icon: Icons.download_for_offline_outlined,
              title: 'Background downloads are not ready',
              message: manager.initializationError ??
                  'PAXI could not initialize the device download service.',
            );
          }
          if (items.isEmpty) {
            return const PaxiEmptyState(
              icon: Icons.download_for_offline_outlined,
              title: 'Your downloads live here',
              message:
                  'Open a published PAXI movie and choose Download. Your transfer can continue while PAXI is in the background.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) => _DownloadCard(item: items[index]),
          );
        },
      ),
    );
  }
}

class _LocalVideoEntry {
  const _LocalVideoEntry({
    required this.name,
    required this.file,
    required this.bytes,
  });

  final String name;
  final File file;
  final int bytes;
}

class _LocalVideosTab extends StatefulWidget {
  const _LocalVideosTab();

  @override
  State<_LocalVideosTab> createState() => _LocalVideosTabState();
}

class _LocalVideosTabState extends State<_LocalVideosTab> {
  final List<_LocalVideoEntry> _videos = [];
  bool _picking = false;
  String? _error;

  Future<void> _pickVideos() async {
    if (_picking) { return; }
    setState(() {
      _picking = true;
      _error = null;
    });

    try {
      final selected = await FilePicker.pickFiles(
        dialogTitle: 'Choose videos from your device',
        type: FileType.video,
      );
      if (!mounted || selected.isEmpty) { return; }

      final knownPaths = _videos.map((entry) => entry.file.path).toSet();
      final added = <_LocalVideoEntry>[];
      var unavailableCount = 0;

      for (final picked in selected) {
        final path = picked.path;
        if (path == null || path.isEmpty) {
          unavailableCount++;
          continue;
        }
        final file = File(path);
        if (!await file.exists()) {
          unavailableCount++;
          continue;
        }
        if (knownPaths.contains(file.path) ||
            added.any((entry) => entry.file.path == file.path)) {
          continue;
        }
        final bytes = await file.length();
        added.add(_LocalVideoEntry(name: picked.name, file: file, bytes: bytes));
      }

      if (!mounted) { return; }
      setState(() {
        _videos.addAll(added);
        if (added.isEmpty && unavailableCount > 0) {
          _error =
              'Some selected videos could not be opened. Choose files stored locally on this device.';
        }
      });
    } catch (error) {
      if (mounted) {
        setState(() => _error = error.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) { setState(() => _picking = false); }
    }
  }

  Future<void> _playVideo(_LocalVideoEntry video) async {
    if (!await video.file.exists()) {
      if (mounted) {
        setState(() => _error =
            'This video is no longer available at its saved location. Select it again.');
      }
      return;
    }
    if (!mounted) { return; }
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => PaxiVideoPlayerPage(
          localFile: video.file,
          title: video.name,
          isPreview: false,
        ),
      ),
    );
  }

  String _formatBytes(int bytes) {
    const mb = 1024 * 1024;
    const gb = 1024 * mb;
    if (bytes >= gb) { return '${(bytes / gb).toStringAsFixed(1)} GB'; }
    if (bytes >= mb) { return '${(bytes / mb).toStringAsFixed(1)} MB'; }
    return '${(bytes / 1024).toStringAsFixed(0)} KB';
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
          child: PaxiSurface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.folder_special_rounded,
                      color: PaxiColors.goldOnDark,
                      size: 23,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        'Videos on this device',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    Text(
                      '${_videos.length}',
                      style: const TextStyle(
                        color: PaxiColors.goldOnDark,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Choose videos from your phone using the system file browser. PAXI only receives access to the files you select.',
                  style: TextStyle(
                    color: PaxiColors.textSecondary,
                    height: 1.4,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 13),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _picking ? null : _pickVideos,
                    icon: _picking
                        ? const SizedBox(
                            height: 17,
                            width: 17,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.video_library_outlined),
                    label: Text(
                      _picking ? 'Opening file browser…' : 'Browse local videos',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Material(
              color: colors.errorContainer,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Icon(Icons.error_outline_rounded, color: colors.onErrorContainer),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _error!,
                        style: TextStyle(color: colors.onErrorContainer, fontSize: 12),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Dismiss',
                      onPressed: () => setState(() => _error = null),
                      icon: Icon(Icons.close_rounded, color: colors.onErrorContainer),
                    ),
                  ],
                ),
              ),
            ),
          ),
        Expanded(
          child: _videos.isEmpty
              ? const PaxiEmptyState(
                  icon: Icons.video_collection_outlined,
                  title: 'No local videos selected',
                  message:
                      'Tap Browse local videos to choose a video file supported by your device.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: _videos.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final video = _videos[index];
                    return PaxiSurface(
                      padding: const EdgeInsets.all(13),
                      child: Row(
                        children: [
                          Container(
                            width: 54,
                            height: 64,
                            decoration: BoxDecoration(
                              color: PaxiColors.cardAlt,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.movie_creation_outlined,
                              color: PaxiColors.goldOnDark,
                              size: 27,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  video.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.w800),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  'On device • ${_formatBytes(video.bytes)}',
                                  style: const TextStyle(
                                    color: PaxiColors.textSecondary,
                                    fontSize: 11,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                FilledButton.tonalIcon(
                                  onPressed: () => _playVideo(video),
                                  icon: const Icon(Icons.play_arrow_rounded, size: 17),
                                  label: const Text('Play video'),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Remove from this list',
                            onPressed: () => setState(() => _videos.removeAt(index)),
                            icon: const Icon(Icons.remove_circle_outline_rounded),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _DownloadCard extends ConsumerWidget {
  const _DownloadCard({required this.item});

  final PaxiDownloadEntry item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final manager = ref.read(paxiDownloadManagerProvider);

    return PaxiSurface(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 64,
                decoration: BoxDecoration(
                  color: PaxiColors.cardAlt,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.movie_outlined,
                  color: PaxiColors.goldOnDark,
                  size: 26,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      item.statusLabel,
                      style: const TextStyle(
                        color: PaxiColors.goldOnDark,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (item.isActive) ...[
                      const SizedBox(height: 9),
                      LinearProgressIndicator(
                        value: item.progress,
                        minHeight: 5,
                        backgroundColor: PaxiColors.cardAlt,
                        color: PaxiColors.gold,
                        borderRadius: BorderRadius.circular(5),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        item.progress == null
                            ? 'Waiting for a connection'
                            : '${(item.progress! * 100).round()}% complete',
                        style: const TextStyle(
                          color: PaxiColors.textSecondary,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (item.error != null) ...[
            const SizedBox(height: 10),
            Text(
              item.error!,
              style: const TextStyle(
                color: PaxiColors.textSecondary,
                fontSize: 11,
                height: 1.4,
              ),
            ),
          ],
          if (item.isComplete && !item.completionPending)
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: Text(
                'Saved securely inside PAXI app storage.',
                style: TextStyle(
                  color: PaxiColors.textSecondary,
                  fontSize: 11,
                ),
              ),
            ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (item.isActive)
                OutlinedButton.icon(
                  onPressed: () => _runAction(
                    context,
                    () => manager.pauseDownload(item.taskId),
                  ),
                  icon: const Icon(Icons.pause_rounded, size: 17),
                  label: const Text('Pause'),
                ),
              if (item.isActive || item.isPaused)
                TextButton.icon(
                  onPressed: () => _runAction(
                    context,
                    () => manager.cancelDownload(item.taskId),
                  ),
                  icon: const Icon(Icons.close_rounded, size: 17),
                  label: const Text('Cancel'),
                ),
              if (item.isPaused || item.canRetry)
                FilledButton.icon(
                  onPressed: () => _runAction(
                    context,
                    () => manager.resumeOrRetryDownload(item.taskId),
                  ),
                  icon: Icon(
                    item.isPaused
                        ? Icons.play_arrow_rounded
                        : Icons.refresh_rounded,
                    size: 17,
                  ),
                  label: Text(item.isPaused ? 'Resume' : 'Retry'),
                ),
              if (item.completionPending)
                OutlinedButton.icon(
                  onPressed: () => _runAction(
                    context,
                    () => manager.retryCompletion(item.taskId),
                  ),
                  icon: const Icon(Icons.sync_rounded, size: 17),
                  label: const Text('Confirm saved download'),
                ),
              if (item.failurePending)
                OutlinedButton.icon(
                  onPressed: () => _runAction(
                    context,
                    () => manager.retryCompletion(item.taskId),
                  ),
                  icon: const Icon(Icons.sync_rounded, size: 17),
                  label: const Text('Confirm interruption'),
                ),
              if (item.isComplete && !item.completionPending)
                FilledButton.icon(
                  onPressed: () => _playOffline(context, manager),
                  icon: const Icon(Icons.play_arrow_rounded, size: 17),
                  label: const Text('Play offline'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _playOffline(
    BuildContext context,
    PaxiDownloadManager manager,
  ) async {
    try {
      final file = await manager.getCompletedFile(item.taskId);
      if (!context.mounted) { return; }
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => PaxiVideoPlayerPage(
            localFile: file,
            title: item.title,
            isPreview: false,
          ),
        ),
      );
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  Future<void> _runAction(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error.toString().replaceFirst('Exception: ', ''),
            ),
          ),
        );
      }
    }
  }
}
