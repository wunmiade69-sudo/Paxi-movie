import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_providers.dart';
import '../../core/theme/paxi_theme.dart';
import '../../core/widgets/paxi_components.dart';
import '../catalogue/presentation/movie_details_page.dart';
import '../local_videos/local_videos_page.dart';
import 'data/paxi_download_manager.dart';

class DownloadsPage extends ConsumerWidget {
  const DownloadsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final manager = ref.watch(paxiDownloadManagerProvider);
    final downloads = ref.watch(paxiDownloadsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Downloads'),
        actions: [
          IconButton(
            tooltip: 'Browse videos on this device',
            onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute(builder: (_) => const LocalVideosPage()),
            ),
            icon: const Icon(Icons.video_library_outlined),
          ),
          IconButton(
            tooltip: 'Refresh downloads',
            onPressed: () => ref.invalidate(paxiDownloadsProvider),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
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
      if (!context.mounted) return;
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
