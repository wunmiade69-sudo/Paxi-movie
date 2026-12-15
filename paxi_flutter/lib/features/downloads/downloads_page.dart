import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
          final completed = items
              .where((item) => item.isComplete && !item.completionPending)
              .toList();
          final queue = completed
              .map(
                (entry) => PaxiVideoQueueItem(
                  title: entry.title,
                  loadFile: () => manager.getCompletedFile(entry.taskId),
                ),
              )
              .toList();
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final completedIndex = completed.indexWhere(
                (entry) => entry.taskId == items[index].taskId,
              );
              return _DownloadCard(
                item: items[index],
                queueItems: queue,
                initialQueueIndex: completedIndex < 0 ? 0 : completedIndex,
              );
            },
          );
        },
      ),
    );
  }
}

enum _LocalVideoSort { newest, oldest, recentlyModified }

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
  bool _galleryQueryRunning = false;
  bool _changeNotifyStarted = false;
  _LocalVideoSort _sort = _LocalVideoSort.newest;
  Timer? _mediaChangeDebounce;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scrollController.addListener(_handleScroll);
    PhotoManager.addChangeCallback(_handleMediaChanged);
    unawaited(_loadGallery(requestPermission: true));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _mediaChangeDebounce?.cancel();
    PhotoManager.removeChangeCallback(_handleMediaChanged);
    if (_changeNotifyStarted) unawaited(PhotoManager.stopChangeNotify());
    _scrollController
      ..removeListener(_handleScroll)
      ..dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _hasPermission) {
      unawaited(_loadGallery(requestPermission: false, quiet: true));
    }
  }

  void _handleMediaChanged(MethodCall call) {
    if (!mounted || !_hasPermission) return;
    _mediaChangeDebounce?.cancel();
    _mediaChangeDebounce = Timer(const Duration(milliseconds: 900), () {
      if (mounted) {
        unawaited(_loadGallery(requestPermission: false, quiet: true));
      }
    });
  }

  Future<void> _startMediaChangeNotifications() async {
    if (_changeNotifyStarted) return;
    try {
      await PhotoManager.startChangeNotify();
      _changeNotifyStarted = true;
    } catch (_) {
      // Resume and pull-to-refresh remain available if native notifications fail.
    }
  }

  FilterOptionGroup get _galleryFilter {
    switch (_sort) {
      case _LocalVideoSort.newest:
        return FilterOptionGroup(
          orders: [OrderOption(type: OrderOptionType.createDate, asc: false)],
        );
      case _LocalVideoSort.oldest:
        return FilterOptionGroup(
          orders: [OrderOption(type: OrderOptionType.createDate, asc: true)],
        );
      case _LocalVideoSort.recentlyModified:
        return FilterOptionGroup(
          orders: [OrderOption(type: OrderOptionType.updateDate, asc: false)],
        );
    }
  }

  Future<void> _changeSort(_LocalVideoSort value) async {
    if (_sort == value) return;
    setState(() => _sort = value);
    await _loadGallery(requestPermission: false);
  }

  void _handleScroll() {
    if (!_scrollController.hasClients || !_hasMore || _loadingMore) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 480) {
      unawaited(_loadNextPage());
    }
  }

  Future<void> _loadGallery({
    required bool requestPermission,
    bool quiet = false,
  }) async {
    if (!mounted || _galleryQueryRunning || _loadingMore) return;
    _galleryQueryRunning = true;
    setState(() {
      if (!quiet || !_hasPermission) _loading = true;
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

      await _startMediaChangeNotifications();
      final paths = await PhotoManager.getAssetPathList(
        type: RequestType.video,
        onlyAll: true,
        filterOption: _galleryFilter,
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
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'PAXI could not refresh the device video library. Check media access and try again.';
          _loading = false;
        });
      }
    } finally {
      _galleryQueryRunning = false;
      if (mounted && _loading && _hasPermission) {
        setState(() => _loading = false);
      }
    }
  }

  PaxiVideoQueueItem _queueItemFor(AssetEntity asset) {
    final assetTitle = asset.title?.trim();
    final title = assetTitle != null && assetTitle.isNotEmpty
        ? assetTitle
        : 'On-device video';
    return PaxiVideoQueueItem(
      title: title,
      loadFile: () => asset.file,
      releaseFile: Platform.isIOS
          ? (file) async {
              try {
                await file.delete();
              } catch (_) {
                // A temporary iOS export may already have been released.
              }
            }
          : null,
    );
  }

  Future<List<PaxiVideoQueueItem>> _loadMoreQueueItems() async {
    final path = _allVideos;
    if (path == null || !_hasMore || _loadingMore) return [];
    setState(() => _loadingMore = true);
    try {
      final nextPage = await path.getAssetListPaged(
        page: _page,
        size: _pageSize,
      );
      if (!mounted) return [];
      setState(() {
        _videos.addAll(nextPage);
        _page++;
        _hasMore = _videos.length < _totalCount && nextPage.isNotEmpty;
      });
      return nextPage.map(_queueItemFor).toList();
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'More videos could not be loaded. Scroll to try again.';
        });
      }
      return [];
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _loadNextPage() async {
    await _loadMoreQueueItems();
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
      final queue = _videos.map(_queueItemFor).toList();
      final queueIndex = _videos.indexWhere((video) => video.id == asset.id);
      await Navigator.of(context, rootNavigator: true).push<void>(
        MaterialPageRoute(
          builder: (_) => PaxiVideoPlayerPage(
            localFile: file,
            title: (asset.title?.trim().isNotEmpty ?? false)
                ? asset.title!.trim()
                : 'On-device video',
            isPreview: false,
            queueItems: queue,
            initialQueueIndex: queueIndex < 0 ? 0 : queueIndex,
            loadMoreQueueItems: _hasMore ? _loadMoreQueueItems : null,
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
                            : 'Automatically scanning your device gallery',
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
                PopupMenuButton<_LocalVideoSort>(
                  tooltip: 'Sort videos',
                  icon: const Icon(Icons.sort_rounded),
                  onSelected: _changeSort,
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: _LocalVideoSort.newest,
                      child: Row(
                        children: [
                          const Icon(Icons.fiber_new_rounded, size: 18),
                          const SizedBox(width: 10),
                          const Text('Newest first'),
                          if (_sort == _LocalVideoSort.newest) ...[
                            const Spacer(),
                            const Icon(Icons.check_rounded, size: 18),
                          ],
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: _LocalVideoSort.oldest,
                      child: Row(
                        children: [
                          const Icon(Icons.history_rounded, size: 18),
                          const SizedBox(width: 10),
                          const Text('Oldest first'),
                          if (_sort == _LocalVideoSort.oldest) ...[
                            const Spacer(),
                            const Icon(Icons.check_rounded, size: 18),
                          ],
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: _LocalVideoSort.recentlyModified,
                      child: Row(
                        children: [
                          const Icon(Icons.update_rounded, size: 18),
                          const SizedBox(width: 10),
                          const Text('Recently modified'),
                          if (_sort == _LocalVideoSort.recentlyModified) ...[
                            const Spacer(),
                            const Icon(Icons.check_rounded, size: 18),
                          ],
                        ],
                      ),
                    ),
                  ],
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
          child: RefreshIndicator(
            color: PaxiColors.gold,
            onRefresh: () => _loadGallery(
              requestPermission: false,
              quiet: true,
            ),
            child: _videos.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: const [
                      SizedBox(
                        height: 340,
                        child: PaxiEmptyState(
                          icon: Icons.video_collection_outlined,
                          title: 'No videos found',
                          message: 'New videos added to your gallery will appear here automatically. Pull down to scan again.',
                        ),
                      ),
                    ],
                  )
                : GridView.builder(
                    controller: _scrollController,
                    physics: const AlwaysScrollableScrollPhysics(),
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
  const _DownloadCard({
    required this.item,
    required this.queueItems,
    required this.initialQueueIndex,
  });

  final PaxiDownloadEntry item;
  final List<PaxiVideoQueueItem> queueItems;
  final int initialQueueIndex;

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
      await Navigator.of(context, rootNavigator: true).push<void>(
        MaterialPageRoute(
          builder: (_) => PaxiVideoPlayerPage(
            localFile: file,
            title: item.title,
            isPreview: false,
            queueItems: queueItems,
            initialQueueIndex: initialQueueIndex,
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
