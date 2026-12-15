import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:photo_manager/photo_manager.dart';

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

class _LocalVideosTab extends StatefulWidget {
  const _LocalVideosTab();

  @override
  State<_LocalVideosTab> createState() => _LocalVideosTabState();
}

class _LocalVideosTabState extends State<_LocalVideosTab>
    with WidgetsBindingObserver {
  static const _pageSize = 48;
  static const _permissionRequestOption = PermissionRequestOption(
    androidPermission: AndroidPermission(
      type: RequestType.video,
      mediaLocation: false,
    ),
  );

  final ScrollController _scrollController = ScrollController();
  final List<AssetEntity> _videos = [];
  AssetPathEntity? _allVideos;
  int _page = 0;
  int _totalCount = 0;
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  bool _hasPermission = false;
  bool _limitedAccess = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scrollController.addListener(_handleScroll);
    unawaited(_loadGallery(requestPermission: true));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scrollController
      ..removeListener(_handleScroll)
      ..dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _hasPermission) {
      unawaited(_loadGallery(requestPermission: false));
    }
  }

  void _handleScroll() {
    if (!_scrollController.hasClients || !_hasMore || _loadingMore) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 480) {
      unawaited(_loadNextPage());
    }
  }

  Future<void> _loadGallery({required bool requestPermission}) async {
    if (!mounted || _loadingMore) return;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final PermissionState permission = requestPermission
          ? await PhotoManager.requestPermissionExtend(
              requestOption: _permissionRequestOption,
            )
          : await PhotoManager.getPermissionState(
              requestOption: _permissionRequestOption,
            );

      if (!mounted) return;
      if (!permission.isAuth && !permission.hasAccess) {
        setState(() {
          _hasPermission = false;
          _limitedAccess = false;
          _loading = false;
          _videos.clear();
          _totalCount = 0;
          _hasMore = false;
        });
        return;
      }

      final paths = await PhotoManager.getAssetPathList(
        type: RequestType.video,
        onlyAll: true,
      );

      if (!mounted) return;
      if (paths.isEmpty) {
        setState(() {
          _hasPermission = true;
          _limitedAccess = !permission.isAuth;
          _allVideos = null;
          _videos.clear();
          _totalCount = 0;
          _hasMore = false;
          _loading = false;
        });
        return;
      }

      final allVideos = paths.first;
      final total = await allVideos.assetCountAsync;
      final firstPage = await allVideos.getAssetListPaged(
        page: 0,
        size: _pageSize,
      );

      if (!mounted) return;
      setState(() {
        _hasPermission = true;
        _limitedAccess = !permission.isAuth;
        _allVideos = allVideos;
        _videos
          ..clear()
          ..addAll(firstPage);
        _page = 1;
        _totalCount = total;
        _hasMore = _videos.length < total && firstPage.isNotEmpty;
        _loading = false;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = 'PAXI could not read the device video library. Check media access and try again.';
          _loading = false;
        });
      }
    }
  }

  Future<void> _loadNextPage() async {
    final path = _allVideos;
    if (path == null || !_hasMore || _loadingMore) return;
    setState(() => _loadingMore = true);
    try {
      final nextPage = await path.getAssetListPaged(
        page: _page,
        size: _pageSize,
      );
      if (!mounted) return;
      setState(() {
        _videos.addAll(nextPage);
        _page++;
        _hasMore = _videos.length < _totalCount && nextPage.isNotEmpty;
        _loadingMore = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loadingMore = false;
          _error = 'More videos could not be loaded. Scroll to try again.';
        });
      }
    }
  }

  Future<void> _manageLimitedAccess() async {
    try {
      await PhotoManager.presentLimited(type: RequestType.video);
      await _loadGallery(requestPermission: false);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'The selected video access could not be updated.');
      }
    }
  }

  Future<void> _openSettings() async {
    try {
      await PhotoManager.openSetting();
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'PAXI could not open the device permission settings.');
      }
    }
  }

  Future<void> _playVideo(AssetEntity asset) async {
    try {
      final file = await asset.file;
      if (file == null || !await file.exists()) {
        if (mounted) {
          setState(() => _error = 'This video is not available locally. It may still be stored in cloud backup.');
        }
        return;
      }
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => PaxiVideoPlayerPage(
            localFile: file,
            title: (asset.title?.trim().isNotEmpty ?? false)
              ? asset.title!.trim()
              : 'On-device video',
            isPreview: false,
          ),
        ),
      );
      // photo_manager creates a temporary local copy for iOS library assets.
      if (Platform.isIOS) {
        try {
          await file.delete();
        } catch (_) {}
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'This video could not be opened by the PAXI player.');
      }
    }
  }

  String _formatDuration(int seconds) {
    final duration = Duration(seconds: seconds);
    final h = duration.inHours;
    final m = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  Widget _buildPermissionState(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: PaxiSurface(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.video_library_outlined,
                color: PaxiColors.goldOnDark,
                size: 42,
              ),
              const SizedBox(height: 14),
              Text(
                'Allow access to your videos',
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              const Text(
                'PAXI can automatically display the videos in your device gallery after you grant media access. It does not upload or copy your videos into PAXI.',
                style: TextStyle(
                  color: PaxiColors.textSecondary,
                  height: 1.45,
                  fontSize: 12,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => _loadGallery(requestPermission: true),
                  icon: const Icon(Icons.perm_media_outlined),
                  label: const Text('Grant video access'),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _openSettings,
                child: const Text('Open app settings'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVideoTile(AssetEntity asset) {
    final assetTitle = asset.title?.trim();
    final displayTitle = assetTitle != null && assetTitle.isNotEmpty
        ? assetTitle
        : 'Video';
    return InkWell(
      borderRadius: BorderRadius.circular(13),
      onTap: () => _playVideo(asset),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: Stack(
          fit: StackFit.expand,
          children: [
            FutureBuilder<Uint8List?>(
              future: asset.thumbnailDataWithSize(
                const ThumbnailSize(360, 240),
              ),
              builder: (context, snapshot) {
                final bytes = snapshot.data;
                if (bytes == null) {
                  return Container(
                    color: PaxiColors.cardAlt,
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.movie_outlined,
                      color: PaxiColors.goldOnDark,
                      size: 36,
                    ),
                  );
                }
                return Image.memory(bytes, fit: BoxFit.cover);
              },
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.82),
                    ],
                    stops: const [0.42, 1],
                  ),
                ),
              ),
            ),
            const Center(
              child: CircleAvatar(
                radius: 22,
                backgroundColor: Color(0x99000000),
                child: Icon(
                  Icons.play_arrow_rounded,
                  color: Colors.white,
                  size: 30,
                ),
              ),
            ),
            Positioned(
              left: 9,
              right: 8,
              bottom: 9,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    displayTitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    _formatDuration(asset.duration),
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 10,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: PaxiColors.gold),
      );
    }
    if (!_hasPermission) {
      return _buildPermissionState(context);
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: PaxiSurface(
            child: Row(
              children: [
                const Icon(
                  Icons.video_library_rounded,
                  color: PaxiColors.goldOnDark,
                  size: 22,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Device video library',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _limitedAccess
                            ? 'Showing videos you allowed PAXI to access'
                            : 'Your on-device videos, ready to play',
                        style: const TextStyle(
                          color: PaxiColors.textSecondary,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  _totalCount.toString(),
                  style: const TextStyle(
                    color: PaxiColors.goldOnDark,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh gallery',
                  onPressed: () => _loadGallery(requestPermission: false),
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
          ),
        ),
        if (_limitedAccess)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _manageLimitedAccess,
                icon: const Icon(Icons.photo_library_outlined, size: 17),
                label: const Text('Manage selected videos'),
              ),
            ),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Material(
              color: Theme.of(context).colorScheme.errorContainer,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onErrorContainer,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setState(() => _error = null),
                      icon: const Icon(Icons.close_rounded, size: 18),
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
                  title: 'No videos found',
                  message: 'Videos stored in your device gallery will appear here automatically.',
                )
              : GridView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 22),
                  itemCount: _videos.length + (_hasMore ? 1 : 0),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 0.78,
                  ),
                  itemBuilder: (context, index) {
                    if (index >= _videos.length) {
                      return const Center(
                        child: CircularProgressIndicator(
                          color: PaxiColors.gold,
                        ),
                      );
                    }
                    return _buildVideoTile(_videos[index]);
                  },
                ),
        ),
        if (_loadingMore)
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: LinearProgressIndicator(color: PaxiColors.gold),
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
