import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/paxi_theme.dart';
import '../catalogue/presentation/movie_details_page.dart';
import 'data/local_video_library_repository.dart';

const MethodChannel _localVideoThumbnailChannel =
    MethodChannel('com.paxi.movie/local_video_thumbnails');

class LocalVideosPage extends StatefulWidget {
  const LocalVideosPage({super.key});

  @override
  State<LocalVideosPage> createState() => _LocalVideosPageState();
}

class _LocalVideosPageState extends State<LocalVideosPage> {
  final LocalVideoLibraryRepository _repository =
      LocalVideoLibraryRepository();
  final TextEditingController _searchController = TextEditingController();
  List<PaxiLocalVideo> _videos = const <PaxiLocalVideo>[];
  bool _loading = true;
  bool _importing = false;
  String? _importStatus;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _loadVideos();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadVideos() async {
    if (mounted) {
      setState(() => _loading = true);
    }
    try {
      final videos = await _repository.loadVideos();
      if (mounted) {
        setState(() => _videos = videos);
      }
    } catch (_) {
      if (mounted) {
        _message('PAXI could not open its local video library.');
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _importVideos() async {
    if (_importing) {
      return;
    }
    setState(() {
      _importing = true;
      _importStatus = 'Choose videos from your device…';
    });
    try {
      final result = await _repository.importFromDevice(
        onProgress: (name, current, total) {
          if (mounted) {
            setState(() => _importStatus = 'Importing $current of $total: $name');
          }
        },
      );
      await _loadVideos();
      if (!mounted) {
        return;
      }
      if (result.imported.isEmpty && result.skippedNames.isEmpty) {
        setState(() => _importStatus = null);
        return;
      }
      final importedCount = result.imported.length;
      final skippedCount = result.skippedNames.length;
      final plural = importedCount == 1 ? '' : 's';
      final message = skippedCount == 0
          ? '$importedCount video$plural added to PAXI.'
          : '$importedCount added. $skippedCount could not be imported.';
      setState(() => _importStatus = null);
      _message(message);
    } catch (error) {
      if (mounted) {
        setState(() => _importStatus = null);
        _message(error.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) {
        setState(() => _importing = false);
      }
    }
  }

  Future<void> _removeVideo(PaxiLocalVideo video) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove video from PAXI?'),
        content: Text(
          '“${video.title}” will be removed from PAXI’s private local library. '
          'The original video on your device will not be deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remove from PAXI'),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      return;
    }
    try {
      await _repository.removeFromPaxi(video);
      await _loadVideos();
      if (mounted) {
        _message('Video removed from PAXI. Original file untouched.');
      }
    } catch (error) {
      if (mounted) {
        _message(error.toString());
      }
    }
  }

  void _playVideo(int index) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => PaxiVideoPlayerPage(
          localQueue: _visibleVideos,
          initialLocalQueueIndex: index,
          isPreview: false,
        ),
      ),
    );
  }

  void _message(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(value)));
  }

  List<PaxiLocalVideo> get _visibleVideos {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) {
      return _videos;
    }
    return _videos
        .where((video) => video.title.toLowerCase().contains(query))
        .toList(growable: false);
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) {
      return '$bytes B';
    }
    final kb = bytes / 1024;
    if (kb < 1024) {
      final label = kb.toStringAsFixed(1);
      return '$label KB';
    }
    final mb = kb / 1024;
    if (mb < 1024) {
      final label = mb.toStringAsFixed(1);
      return '$label MB';
    }
    final label = (mb / 1024).toStringAsFixed(2);
    return '$label GB';
  }

  @override
  Widget build(BuildContext context) {
    final videos = _visibleVideos;
    final totalBytes = _videos.fold<int>(0, (sum, video) => sum + video.sizeBytes);

    return Scaffold(
      appBar: AppBar(
        title: const Text('On this device'),
        actions: [
          IconButton(
            tooltip: 'Refresh local videos',
            onPressed: _loading || _importing ? null : _loadVideos,
            icon: const Icon(Icons.refresh_rounded),
          ),
          IconButton(
            tooltip: 'Import videos',
            onPressed: _importing ? null : _importVideos,
            icon: const Icon(Icons.add_to_photos_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: PaxiColors.gold,
        onRefresh: _loadVideos,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: _LocalLibraryHeader(
                  count: _videos.length,
                  storageLabel: _formatBytes(totalBytes),
                  importing: _importing,
                  status: _importStatus,
                  onImport: _importVideos,
                ),
              ),
            ),
            if (_videos.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: TextField(
                    controller: _searchController,
                    onChanged: (value) => setState(() => _query = value),
                    decoration: InputDecoration(
                      hintText: 'Search your videos',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _query = '');
                              },
                              icon: const Icon(Icons.close_rounded),
                            ),
                      filled: true,
                      fillColor: PaxiColors.card,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
              ),
            if (_loading && _videos.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: CircularProgressIndicator(color: PaxiColors.gold),
                ),
              )
            else if (_videos.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _LocalLibraryEmptyState(onImport: _importVideos),
              )
            else if (videos.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Text(
                    'No videos match that search.',
                    style: TextStyle(color: PaxiColors.textSecondary),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 26),
                sliver: SliverGrid(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final video = videos[index];
                      return _LocalVideoCard(
                        video: video,
                        sizeLabel: _formatBytes(video.sizeBytes),
                        onTap: () => _playVideo(index),
                        onRemove: () => _removeVideo(video),
                      );
                    },
                    childCount: videos.length,
                  ),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 14,
                    childAspectRatio: 0.78,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _LocalLibraryHeader extends StatelessWidget {
  const _LocalLibraryHeader({
    required this.count,
    required this.storageLabel,
    required this.importing,
    required this.status,
    required this.onImport,
  });

  final int count;
  final String storageLabel;
  final bool importing;
  final String? status;
  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFF3A2C18), Color(0xFF1B1A1D)],
        ),
        border: Border.all(color: PaxiColors.gold.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: PaxiColors.gold.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.video_library_rounded,
                  color: PaxiColors.goldOnDark,
                  size: 25,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Your video library',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 17,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$count videos  ·  $storageLabel',
                      style: const TextStyle(
                        color: PaxiColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          const Text(
            'Choose videos from your device to add them to PAXI. They are copied into PAXI’s private storage for playback; your original files stay where they are.',
            style: TextStyle(
              color: PaxiColors.textSecondary,
              fontSize: 12,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: importing ? null : onImport,
              icon: importing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.black,
                      ),
                    )
                  : const Icon(Icons.add_rounded),
              label: Text(importing ? 'Importing videos…' : 'Import videos from device'),
              style: FilledButton.styleFrom(
                backgroundColor: PaxiColors.gold,
                foregroundColor: Colors.black,
                minimumSize: const Size.fromHeight(46),
              ),
            ),
          ),
          if (status != null) ...[
            const SizedBox(height: 10),
            const LinearProgressIndicator(
              minHeight: 3,
              color: PaxiColors.gold,
              backgroundColor: Colors.white12,
            ),
            const SizedBox(height: 7),
            Text(
              status!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: PaxiColors.textSecondary,
                fontSize: 11,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _LocalLibraryEmptyState extends StatelessWidget {
  const _LocalLibraryEmptyState({required this.onImport});

  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 82,
              height: 82,
              decoration: BoxDecoration(
                color: PaxiColors.card,
                borderRadius: BorderRadius.circular(25),
              ),
              child: const Icon(
                Icons.video_collection_outlined,
                color: PaxiColors.goldOnDark,
                size: 42,
              ),
            ),
            const SizedBox(height: 17),
            const Text(
              'No local videos yet',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            const Text(
              'Import videos from your phone to watch them in PAXI. Select one video or several to create a playlist with Previous and Next controls.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: PaxiColors.textSecondary,
                fontSize: 12,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 18),
            OutlinedButton.icon(
              onPressed: onImport,
              icon: const Icon(Icons.folder_open_rounded),
              label: const Text('Browse device videos'),
            ),
          ],
        ),
      ),
    );
  }
}

class _LocalVideoCard extends StatelessWidget {
  const _LocalVideoCard({
    required this.video,
    required this.sizeLabel,
    required this.onTap,
    required this.onRemove,
  });

  final PaxiLocalVideo video;
  final String sizeLabel;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: PaxiColors.card,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _LocalVideoThumbnail(video: video),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.48),
                        ],
                      ),
                    ),
                  ),
                  const Center(
                    child: CircleAvatar(
                      radius: 25,
                      backgroundColor: Color(0xCC000000),
                      child: Icon(
                        Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 34,
                      ),
                    ),
                  ),
                  Positioned(
                    right: 5,
                    top: 5,
                    child: Material(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(24),
                      child: PopupMenuButton<String>(
                        tooltip: 'Video options',
                        padding: EdgeInsets.zero,
                        icon: const Icon(
                          Icons.more_vert_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                        onSelected: (value) {
                          if (value == 'remove') {
                            onRemove();
                          }
                        },
                        itemBuilder: (context) => const [
                          PopupMenuItem<String>(
                            value: 'remove',
                            child: Text('Remove from PAXI'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 9,
                    bottom: 8,
                    child: Text(
                      sizeLabel,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        shadows: <Shadow>[
                          Shadow(color: Colors.black87, blurRadius: 5),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
              child: Text(
                video.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  height: 1.3,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LocalVideoThumbnail extends StatefulWidget {
  const _LocalVideoThumbnail({required this.video});

  final PaxiLocalVideo video;

  @override
  State<_LocalVideoThumbnail> createState() => _LocalVideoThumbnailState();
}

class _LocalVideoThumbnailState extends State<_LocalVideoThumbnail> {
  late Future<Uint8List?> _thumbnail;

  @override
  void initState() {
    super.initState();
    _thumbnail = _loadThumbnail();
  }

  @override
  void didUpdateWidget(covariant _LocalVideoThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.video.file.path != widget.video.file.path) {
      _thumbnail = _loadThumbnail();
    }
  }

  Future<Uint8List?> _loadThumbnail() async {
    try {
      return await _localVideoThumbnailChannel.invokeMethod<Uint8List>(
        'getThumbnail',
        <String, Object>{
          'path': widget.video.file.path,
          'timeMs': 1000,
          'maxWidth': 480,
        },
      );
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: _thumbnail,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes == null) {
          return Container(
            color: PaxiColors.cardAlt,
            alignment: Alignment.center,
            child: const Icon(
              Icons.movie_outlined,
              color: PaxiColors.goldOnDark,
              size: 38,
            ),
          );
        }
        return Image.memory(
          bytes,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => Container(
            color: PaxiColors.cardAlt,
            alignment: Alignment.center,
            child: const Icon(
              Icons.movie_outlined,
              color: PaxiColors.goldOnDark,
              size: 38,
            ),
          ),
        );
      },
    );
  }
}
