import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cross_file/cross_file.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';

import '../../../core/theme/paxi_theme.dart';
import '../../../core/widgets/paxi_components.dart';
import '../data/content_access_repository.dart';
import '../data/movie_social_repository.dart';
import '../data/movie_repository.dart';
import '../../local_videos/data/local_video_library_repository.dart';
import '../domain/movie.dart';
import '../../../app/app_providers.dart';
import '../../../core/routing/paxi_movie_links.dart';

class MovieDetailsPage extends ConsumerStatefulWidget {
  const MovieDetailsPage({required this.movie, super.key});
  final Movie movie;

  @override
  ConsumerState<MovieDetailsPage> createState() => _MovieDetailsPageState();
}

class _MovieDetailsPageState extends ConsumerState<MovieDetailsPage> {
  bool _working = false;
  bool _socialLoading = true;
  bool _likeBusy = false;
  bool _commentBusy = false;
  String? _socialError;
  MovieSocialSummary? _socialSummary;
  List<MovieSocialComment> _comments = const [];
  late final TextEditingController _commentController;

  @override
  void initState() {
    super.initState();
    _commentController = TextEditingController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _loadSocial();
      }
    });
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _loadSocial({bool showLoading = true}) async {
    if (showLoading && mounted) {
      setState(() {
        _socialLoading = true;
        _socialError = null;
      });
    }
    try {
      final client = ref.read(supabaseClientProvider);
      if (client == null || client.auth.currentSession == null) {
        throw Exception('Sign in to view and join the movie community.');
      }
      final repository = MovieSocialRepository(client);
      final summary = await repository.fetchSummary(widget.movie.id);
      final comments = await repository.fetchComments(widget.movie.id);
      if (!mounted) return;
      setState(() {
        _socialSummary = summary;
        _comments = comments;
        _socialError = null;
      });
    } catch (error) {
      if (mounted) {
        setState(() => _socialError = error.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) {
        setState(() => _socialLoading = false);
      }
    }
  }

  Future<void> _toggleLike() async {
    if (_likeBusy || _socialSummary == null) return;
    final client = ref.read(supabaseClientProvider);
    if (client == null || client.auth.currentSession == null) {
      _showMessage('Sign in to like this movie.');
      return;
    }

    setState(() => _likeBusy = true);
    try {
      final summary = await MovieSocialRepository(client).setLiked(
        widget.movie.id,
        liked: !_socialSummary!.likedByUser,
      );
      if (mounted) {
        setState(() => _socialSummary = summary);
      }
    } catch (error) {
      if (mounted) {
        _showMessage(error.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) {
        setState(() => _likeBusy = false);
      }
    }
  }

  Future<void> _submitComment() async {
    if (_commentBusy) return;
    final body = _commentController.text.trim();
    if (body.isEmpty) {
      _showMessage('Write a comment before posting.');
      return;
    }
    if (body.length > 1000) {
      _showMessage('Comments must be 1,000 characters or fewer.');
      return;
    }

    final client = ref.read(supabaseClientProvider);
    if (client == null || client.auth.currentSession == null) {
      _showMessage('Sign in to comment on this movie.');
      return;
    }

    setState(() => _commentBusy = true);
    try {
      await MovieSocialRepository(client).addComment(widget.movie.id, body);
      _commentController.clear();
      await _loadSocial(showLoading: false);
      if (mounted) {
        _showMessage('Your comment has been posted.');
      }
    } catch (error) {
      if (mounted) {
        _showMessage(error.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) {
        setState(() => _commentBusy = false);
      }
    }
  }

  Widget _buildCommunitySection() {
    final summary = _socialSummary;
    return PaxiSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Community',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (summary != null)
                Text(
                  '${summary.commentCount} comments',
                  style: const TextStyle(
                    color: PaxiColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (_socialLoading && summary == null)
            const LinearProgressIndicator(color: PaxiColors.gold),
          if (_socialError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                _socialError!,
                style: const TextStyle(
                  color: PaxiColors.textSecondary,
                  fontSize: 12,
                ),
              ),
            ),
          if (summary != null) ...[
            Row(
              children: [
                FilledButton.tonalIcon(
                  onPressed: _likeBusy ? null : _toggleLike,
                  icon: Icon(
                    summary.likedByUser ? Icons.favorite : Icons.favorite_border,
                    color: summary.likedByUser
                        ? PaxiColors.gold
                        : PaxiColors.textSecondary,
                  ),
                  label: Text(
                    summary.likedByUser
                        ? 'Liked · ${summary.likeCount}'
                        : 'Like · ${summary.likeCount}',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    controller: _commentController,
                    minLines: 2,
                    maxLines: 4,
                    maxLength: 1000,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      hintText: 'Share your thoughts about this movie…',
                      border: OutlineInputBorder(),
                      alignLabelWithHint: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 48,
                  height: 48,
                  child: IconButton.filled(
                    constraints: const BoxConstraints.tightFor(width: 48, height: 48),
                    padding: EdgeInsets.zero,
                    tooltip: 'Post comment',
                    onPressed: _commentBusy ? null : _submitComment,
                    icon: _commentBusy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send_rounded),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_comments.isEmpty)
              const Text(
                'No comments yet. Be the first to start the conversation.',
                style: TextStyle(
                  color: PaxiColors.textSecondary,
                  fontSize: 12,
                ),
              )
            else
              for (final comment in _comments)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundImage: comment.avatarUrl == null
                            ? null
                            : NetworkImage(comment.avatarUrl!),
                        child: comment.avatarUrl == null
                            ? Text(
                                comment.displayName.isNotEmpty
                                    ? comment.displayName[0].toUpperCase()
                                    : 'P',
                              )
                            : null,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              comment.displayName,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              comment.body,
                              style: const TextStyle(
                                color: PaxiColors.textSecondary,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _commentDateLabel(comment.createdAt),
                              style: const TextStyle(
                                color: PaxiColors.textTertiary,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
          ],
        ],
      ),
    );
  }

  String _commentDateLabel(DateTime dateTime) {
    final date = dateTime.toLocal();
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  Future<void> _watch({bool preview = false}) async {
    if (_working) return;
    setState(() => _working = true);
    try {
      final client = ref.read(supabaseClientProvider);
      if (client == null) {
        throw const ContentAccessException(
          'Connect and sign in to your PAXI account first.',
        );
      }
      final repository = ContentAccessRepository(client);
      final media = preview
          ? await repository.authorizePreview(
              movieId: widget.movie.id,
              assetId: widget.movie.previewAssetId!,
              title: widget.movie.title,
            )
          : await repository.authorizeStream(
              widget.movie.id,
              widget.movie.title,
            );

      // Build a queue from PAXI's published catalogue, never from Trakt
      // discovery results. Each item is re-authorized by the backend at the
      // moment the viewer presses Next or Previous.
      var queueMovies = <Movie>[widget.movie];
      var queueIndex = 0;
      if (!preview) {
        try {
          queueMovies = (await MovieRepository(client).getLatestPublished(
            limit: 50,
          )).toList(growable: true);
        } catch (_) {
          queueMovies = <Movie>[widget.movie];
        }
        if (!queueMovies.any((item) => item.id == widget.movie.id)) {
          queueMovies.insert(0, widget.movie);
        }
        queueIndex = queueMovies.indexWhere(
          (item) => item.id == widget.movie.id,
        );
        if (queueIndex < 0) {
          queueMovies.insert(0, widget.movie);
          queueIndex = 0;
        }
      }

      final playbackQueue = preview
          ? const <PaxiPlaybackQueueItem>[]
          : queueMovies
              .map(
                (item) => PaxiPlaybackQueueItem(
                  title: item.title,
                  authorize: () => repository.authorizeStream(
                    item.id,
                    item.title,
                  ),
                ),
              )
              .toList(growable: false);

      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => PaxiVideoPlayerPage(
            media: media,
            isPreview: preview,
            movieQueue: playbackQueue,
            initialMovieQueueIndex: queueIndex,
          ),
        ),
      );
    } catch (error) {
      if (mounted) {
        _showMessage(error.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _working = false);
      }
    }
  }

  Future<void> _download() async {
    if (_working) return;
    setState(() => _working = true);
    try {
      await ref.read(paxiDownloadManagerProvider).startDownload(widget.movie);
      if (mounted) {
        _showMessage('Download authorized and added to your background queue.');
      }
    } catch (error) {
      if (mounted) {
        _showMessage(error.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _working = false);
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }


  Future<void> _shareMovieLink(Uri shareUri) async {
    try {
      final renderBox = context.findRenderObject() as RenderBox?;
      await SharePlus.instance.share(
        ShareParams(
          title: 'PAXI Movie',
          text: 'Watch ${widget.movie.title} on PAXI Movie.\\n$shareUri',
          sharePositionOrigin: renderBox == null
              ? null
              : renderBox.localToGlobal(Offset.zero) & renderBox.size,
        ),
      );
    } catch (error) {
      if (mounted) {
        _showMessage('The movie link could not be shared: $error');
      }
    }
  }

  Future<void> _shareMovieQr(Uri shareUri) async {
    try {
      final painter = QrPainter(
        data: shareUri.toString(),
        version: QrVersions.auto,
        errorCorrectionLevel: QrErrorCorrectLevel.H,
      );
      final imageData = await painter.toImageData(
        1024,
        format: ui.ImageByteFormat.png,
      );
      if (imageData == null) {
        throw StateError('The QR code image could not be generated.');
      }

      final temporaryDirectory = await getTemporaryDirectory();
      final safeSlug = widget.movie.slug.replaceAll(
        RegExp(r'[^a-zA-Z0-9_-]'),
        '_',
      );
      final fileName = 'paxi-movie-$safeSlug-qr.png';
      final qrFile = File('${temporaryDirectory.path}/$fileName');
      await qrFile.writeAsBytes(
        imageData.buffer.asUint8List(
          imageData.offsetInBytes,
          imageData.lengthInBytes,
        ),
        flush: true,
      );

      if (!mounted) return;
      final renderBox = context.findRenderObject() as RenderBox?;
      await SharePlus.instance.share(
        ShareParams(
          title: 'PAXI Movie QR code',
          text: 'Scan this QR code to open ${widget.movie.title} in PAXI Movie.\\n$shareUri',
          files: <XFile>[XFile(qrFile.path)],
          fileNameOverrides: <String>['paxi-movie-qr.png'],
          sharePositionOrigin: renderBox == null
              ? null
              : renderBox.localToGlobal(Offset.zero) & renderBox.size,
        ),
      );
    } catch (error) {
      if (mounted) {
        _showMessage('The QR code could not be shared: $error');
      }
    }
  }

  Future<void> _showShareOptions() async {
    final movie = widget.movie;
    final shareUri = buildPaxiMovieShareUri(movie.slug);

    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        final textTheme = Theme.of(sheetContext).textTheme;
        return Padding(
          padding: const EdgeInsets.fromLTRB(22, 8, 22, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Share movie',
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                movie.title,
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(
                  color: PaxiColors.textSecondary,
                ),
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: QrImageView(
                  data: shareUri.toString(),
                  version: QrVersions.auto,
                  size: 210,
                  backgroundColor: Colors.white,
                  errorCorrectionLevel: QrErrorCorrectLevel.H,
                  semanticsLabel:
                      'QR code to open ${movie.title} in PAXI Movie',
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Scan to open this title in PAXI Movie',
                style: TextStyle(
                  color: PaxiColors.textSecondary,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 12),
              SelectableText(
                shareUri.toString(),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(text: shareUri.toString()),
                        );
                        if (!mounted) return;
                        Navigator.of(sheetContext).pop();
                        _showMessage('PAXI Movie link copied.');
                      },
                      icon: const Icon(Icons.copy_rounded),
                      label: const Text('Copy link'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        unawaited(_shareMovieLink(shareUri));
                      },
                      icon: const Icon(Icons.share_rounded),
                      label: const Text('Share link'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(sheetContext).pop();
                    unawaited(_shareMovieQr(shareUri));
                  },
                  icon: const Icon(Icons.qr_code_2_rounded),
                  label: const Text('Share QR code image'),
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'App link · opens on devices with PAXI Movie installed',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: PaxiColors.textTertiary,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final movie = widget.movie;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Movie details'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'More options',
            icon: const Icon(Icons.more_vert),
            onSelected: (value) {
              if (value == 'share') {
                _showShareOptions();
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem<String>(
                value: 'share',
                child: Row(
                  children: [
                    Icon(Icons.share_outlined),
                    SizedBox(width: 12),
                    Text('Share movie'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Container(
                    color: PaxiColors.cardAlt,
                    child: const Icon(Icons.movie_outlined, size: 54, color: PaxiColors.textTertiary),
                  ),
                  if (movie.backdropUrl != null)
                    Image.network(movie.backdropUrl!, fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink())
                  else if (movie.posterUrl != null)
                    Image.network(movie.posterUrl!, fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(movie.title, style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _InfoPill(label: movie.accessLabel),
            if (movie.year != null) _InfoPill(label: movie.year.toString()),
            if (movie.durationSeconds != null && movie.durationSeconds! > 0)
              _InfoPill(label: '${(movie.durationSeconds! / 60).round()} min'),
            if (movie.language?.isNotEmpty == true) _InfoPill(label: movie.language!),
            if (movie.country?.isNotEmpty == true) _InfoPill(label: movie.country!),
          ]),
          if (movie.description?.isNotEmpty == true) ...[
            const SizedBox(height: 16),
            Text(movie.description!, style: const TextStyle(color: PaxiColors.textSecondary, height: 1.5)),
          ],
          const SizedBox(height: 22),
          const Text('Watch options', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          const Text(
            'PAXI checks the current distribution licence, territory and account entitlement with the server whenever you start playback or a download.',
            style: TextStyle(color: PaxiColors.textSecondary, fontSize: 12, height: 1.45),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _working ? null : () => _watch(),
            icon: _working
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.play_arrow_rounded),
            label: const Text('Watch now'),
          ),
          const SizedBox(height: 9),
          OutlinedButton.icon(
            onPressed: _working || movie.previewAssetId?.isNotEmpty != true
                ? null
                : () => _watch(preview: true),
            icon: const Icon(Icons.visibility_outlined),
            label: Text(
              movie.previewAssetId?.isNotEmpty == true
                  ? 'Watch preview'
                  : 'Preview not available',
            ),
          ),
          if (movie.previewAssetId?.isNotEmpty != true)
            const Padding(
              padding: EdgeInsets.only(top: 5),
              child: Text(
                'A preview will appear when PAXI has a rights-cleared preview asset for this title.',
                style: TextStyle(
                  color: PaxiColors.textTertiary,
                  fontSize: 11,
                  height: 1.4,
                ),
              ),
            ),
          const SizedBox(height: 9),
          OutlinedButton.icon(
            onPressed: _working || !movie.hasDownloadAsset ? null : _download,
            icon: const Icon(Icons.download_outlined),
            label: Text(
              movie.hasDownloadAsset
                  ? 'Download for offline'
                  : 'Download not available',
            ),
          ),
          if (!movie.hasDownloadAsset)
            const Padding(
              padding: EdgeInsets.only(top: 5),
              child: Text(
                'Offline download will appear when an authorised PAXI download asset is published.',
                style: TextStyle(
                  color: PaxiColors.textTertiary,
                  fontSize: 11,
                  height: 1.4,
                ),
              ),
            ),
          const SizedBox(height: 14),
          PaxiSurface(child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.verified_user_outlined, color: PaxiColors.goldOnDark),
            const SizedBox(width: 10),
            const Expanded(child: Text(
              'Access is never decided by this screen alone. If a licence is missing, expired or excludes your country, the backend will block the request and explain why.',
              style: TextStyle(color: PaxiColors.textSecondary, fontSize: 11, height: 1.45),
            )),
          ])),
          const SizedBox(height: 20),
          _buildCommunitySection(),
        ],
      ),
    );
  }
}

class PaxiPlaybackQueueItem {
  const PaxiPlaybackQueueItem({
    required this.title,
    required this.authorize,
  });

  final String title;
  final Future<AuthorizedMedia> Function() authorize;
}

class PaxiVideoPlayerPage extends StatefulWidget {
  const PaxiVideoPlayerPage({
    this.media,
    this.localFile,
    this.title,
    this.movieQueue = const <PaxiPlaybackQueueItem>[],
    this.initialMovieQueueIndex = 0,
    this.localQueue = const <PaxiLocalVideo>[],
    this.initialLocalQueueIndex = 0,
    required this.isPreview,
    super.key,
  }) : assert(media != null || localFile != null || localQueue.length > 0);

  final AuthorizedMedia? media;
  final File? localFile;
  final String? title;
  final List<PaxiPlaybackQueueItem> movieQueue;
  final int initialMovieQueueIndex;
  final List<PaxiLocalVideo> localQueue;
  final int initialLocalQueueIndex;
  final bool isPreview;

  @override
  State<PaxiVideoPlayerPage> createState() => _PaxiVideoPlayerPageState();
}

class _PaxiVideoPlayerPageState extends State<PaxiVideoPlayerPage> {
  static const MethodChannel _deviceControls =
      MethodChannel('com.paxi.movie/player_controls');
  static const MethodChannel _audioBoostChannel =
      MethodChannel('com.paxi.movie/audio_boost');

  late VideoPlayerController _controller;
  Future<void>? _initialization;
  AuthorizedMedia? _currentMedia;
  String? _error;
  String? _seekFeedback;
  Timer? _hideControlsTimer;
  Timer? _feedbackTimer;
  double _volume = 1;
  double _brightness = 0.55;
  double _playerWidth = 0;
  double? _doubleTapX;
  int _activeMovieQueueIndex = 0;
  int _activeLocalQueueIndex = 0;
  bool _controlsVisible = true;
  bool _locked = false;
  bool _landscape = false;
  bool _switching = false;
  bool _lastIsPlaying = false;
  bool _endHandled = false;
  bool? _dragAdjustingVolume;
  String? _levelFeedback;
  Timer? _levelFeedbackTimer;

  @override
  void initState() {
    super.initState();
    _activeMovieQueueIndex = _safeIndex(
      widget.initialMovieQueueIndex,
      widget.movieQueue.length,
    );
    _activeLocalQueueIndex = _safeIndex(
      widget.initialLocalQueueIndex,
      widget.localQueue.length,
    );
    _currentMedia = widget.media;
    _controller = _createInitialController();
    _controller.addListener(_handleControllerChanged);
    _initialization = _initializeController(_controller).then((_) {
      if (!mounted) return;
      _lastIsPlaying = _controller.value.isPlaying;
      setState(() {});
      _scheduleHideControls();
    }).catchError((Object error) {
      if (mounted) {
        setState(() {
          _error = widget.localQueue.isNotEmpty || widget.localFile != null
              ? 'This saved video could not be opened. The file may be damaged or use an unsupported format.'
              : 'This video could not be played. Check your connection and try again.';
        });
      }
    });
    unawaited(_setKeepScreenOn(true));
    unawaited(
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky),
    );
    _scheduleHideControls();
  }

  int _safeIndex(int requested, int length) {
    if (length <= 0) return 0;
    return requested.clamp(0, length - 1).toInt();
  }

  VideoPlayerController _createInitialController() {
    if (widget.localQueue.isNotEmpty) {
      return VideoPlayerController.file(
        widget.localQueue[_activeLocalQueueIndex].file,
      );
    }
    if (widget.localFile != null) {
      return VideoPlayerController.file(widget.localFile!);
    }
    return VideoPlayerController.networkUrl(Uri.parse(widget.media!.url));
  }

  Future<void> _initializeController(
    VideoPlayerController controller,
  ) async {
    await controller.initialize();
    await controller.play();
    await _applyConfiguredVolume(controller, showError: true);
  }

  @override
  void dispose() {
    _hideControlsTimer?.cancel();
    _feedbackTimer?.cancel();
    _levelFeedbackTimer?.cancel();
    if (Platform.isAndroid) {
      unawaited(
        _audioBoostChannel
            .invokeMethod<void>('releaseAllAudioBoosts')
            .catchError((Object _) {}),
      );
    }
    _controller.removeListener(_handleControllerChanged);
    unawaited(_controller.dispose());
    unawaited(_setKeepScreenOn(false));
    if (Platform.isAndroid) {
      unawaited(
        _deviceControls
            .invokeMethod<void>(
              'setBrightness',
              <String, Object>{'value': -1.0},
            )
            .catchError((Object _) {}),
      );
    }
    unawaited(
      SystemChrome.setPreferredOrientations(
        const <DeviceOrientation>[DeviceOrientation.portraitUp],
      ),
    );
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    super.dispose();
  }

  bool get _usingLocalQueue => widget.localQueue.isNotEmpty;

  int get _activeQueueIndex =>
      _usingLocalQueue ? _activeLocalQueueIndex : _activeMovieQueueIndex;

  int get _queueLength =>
      _usingLocalQueue ? widget.localQueue.length : widget.movieQueue.length;

  bool get _canPrevious => _queueLength > 1 && _activeQueueIndex > 0;

  bool get _canNext =>
      _queueLength > 1 && _activeQueueIndex < _queueLength - 1;

  String get _pageTitle {
    if (_usingLocalQueue) {
      return widget.localQueue[_activeLocalQueueIndex].title;
    }
    if (widget.movieQueue.isNotEmpty) {
      return widget.movieQueue[_activeMovieQueueIndex].title;
    }
    return _currentMedia?.title ?? widget.title ?? 'Offline playback';
  }

  Future<void> _setKeepScreenOn(bool enabled) async {
    if (!Platform.isAndroid) return;
    try {
      await _deviceControls.invokeMethod<void>(
        'setKeepScreenOn',
        <String, Object>{'enabled': enabled},
      );
    } on PlatformException {
      // Playback remains available if the platform control cannot be applied.
    } on MissingPluginException {
      // This platform bridge is Android-only.
    }
  }

  Future<void> _setBrightness(double value) async {
    setState(() => _brightness = value);
    if (!Platform.isAndroid) return;
    try {
      await _deviceControls.invokeMethod<void>(
        'setBrightness',
        <String, Object>{'value': value},
      );
    } on PlatformException {
      _showPlayerMessage('Screen brightness could not be changed.');
    } on MissingPluginException {
      _showPlayerMessage('Brightness control is unavailable on this device.');
    }
    _scheduleHideControls();
  }

  int _playerIdOf(VideoPlayerController controller) {
    // The upstream controller exposes this ID as testing-only. PAXI uses it
    // solely to attach its Android audio effect to the matching player.
    // ignore: invalid_use_of_visible_for_testing_member
    return controller.playerId;
  }

  Future<bool> _applyConfiguredVolume(
    VideoPlayerController controller, {
    bool showError = false,
  }) async {
    final requested = _volume.clamp(0.0, 2.0).toDouble();
    await controller.setVolume(requested.clamp(0.0, 1.0).toDouble());
    if (!Platform.isAndroid) return true;

    if (requested <= 1.0) {
      // Remove any enhancement left on the previous queue item.
      try {
        await _audioBoostChannel.invokeMethod<void>('releaseAllAudioBoosts');
      } catch (_) {
        // Normal video_player volume remains usable without an audio effect.
      }
      return true;
    }

    int playerId;
    try {
      playerId = _playerIdOf(controller);
    } catch (_) {
      _volume = 1.0;
      await controller.setVolume(1.0);
      if (showError && mounted) {
        setState(() {});
        _showPlayerMessage(
          'Audio boost is unavailable on this device. Volume remains at 100%.',
        );
      }
      return false;
    }

    // ExoPlayer creates its AudioTrack asynchronously after play(). Retry
    // briefly while that session becomes available, then fail closed at 100%.
    for (var attempt = 0; attempt < 6; attempt++) {
      try {
        await _audioBoostChannel.invokeMethod<void>(
          'setAudioBoost',
          <String, Object>{'playerId': playerId, 'multiplier': requested},
        );
        return true;
      } catch (_) {
        if (attempt < 5) {
          await Future<void>.delayed(const Duration(milliseconds: 120));
        }
      }
    }

    _volume = 1.0;
    await controller.setVolume(1.0);
    if (showError && mounted) {
      setState(() {});
      _showPlayerMessage(
        'Audio boost is unavailable on this device. Volume remains at 100%.',
      );
    }
    return false;
  }

  Future<void> _setVolume(double value) async {
    final maximum = Platform.isAndroid ? 2.0 : 1.0;
    final normalized = value.clamp(0.0, maximum).toDouble();
    final previous = _volume;
    setState(() => _volume = normalized);
    try {
      final boostApplied = await _applyConfiguredVolume(
        _controller,
        showError: true,
      );
      if (boostApplied && normalized > 1.0 && previous <= 1.0 && mounted) {
        _showPlayerMessage(
          'Audio boost is enabled. Increase gradually; some speakers may distort.',
        );
      }
    } catch (_) {
      _showPlayerMessage('Video volume could not be changed.');
    }
    if (!mounted) return;
    _showLevelFeedback('Volume ${(_volume * 100).round()}%');
    _scheduleHideControls();
  }

  void _showLevelFeedback(String message) {
    _levelFeedbackTimer?.cancel();
    setState(() => _levelFeedback = message);
    _levelFeedbackTimer = Timer(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => _levelFeedback = null);
    });
  }

  void _handleVerticalDragStart(DragStartDetails details, Size size) {
    if (_locked || size.width <= 0 || size.height <= 0) return;
    _dragAdjustingVolume = !Platform.isAndroid ||
        details.localPosition.dx < size.width / 2;
    _hideControlsTimer?.cancel();
    setState(() => _controlsVisible = true);
    _showLevelFeedback(
      _dragAdjustingVolume!
          ? 'Volume ${(100 * _volume).round()}%'
          : 'Brightness ${(100 * _brightness).round()}%',
    );
  }

  void _handleVerticalDragUpdate(DragUpdateDetails details, Size size) {
    if (_locked || _dragAdjustingVolume == null || size.height <= 0) return;
    final movement = -details.delta.dy / size.height;
    if (_dragAdjustingVolume!) {
      final maximum = Platform.isAndroid ? 2.0 : 1.0;
      final next = (_volume + movement * maximum).clamp(0.0, maximum).toDouble();
      unawaited(_setVolume(next));
    } else {
      final next = (_brightness + movement).clamp(0.0, 1.0).toDouble();
      unawaited(_setBrightness(next));
      _showLevelFeedback('Brightness ${(next * 100).round()}%');
    }
  }

  void _handleVerticalDragEnd() {
    _dragAdjustingVolume = null;
    _scheduleHideControls();
  }

  void _showPlayerMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _handleControllerChanged() {
    if (!mounted) return;
    final value = _controller.value;
    if (value.isPlaying != _lastIsPlaying) {
      _lastIsPlaying = value.isPlaying;
      setState(() {});
      if (value.isPlaying) {
        _scheduleHideControls();
      } else {
        _hideControlsTimer?.cancel();
      }
    }

    final reachedEnd = value.isInitialized &&
        value.duration > Duration.zero &&
        value.position >= value.duration &&
        !value.isPlaying &&
        !value.isBuffering;
    if (reachedEnd && !_endHandled) {
      _endHandled = true;
      if (_canNext) {
        unawaited(_goNext());
      } else {
        setState(() => _controlsVisible = true);
      }
    }
  }

  void _scheduleHideControls() {
    _hideControlsTimer?.cancel();
    if (!_controller.value.isPlaying || _locked || !_controlsVisible) return;
    _hideControlsTimer = Timer(const Duration(seconds: 5), () {
      if (mounted && !_locked && _controller.value.isPlaying) {
        setState(() => _controlsVisible = false);
      }
    });
  }

  void _toggleControls() {
    if (_locked) return;
    setState(() => _controlsVisible = !_controlsVisible);
    if (_controlsVisible) {
      _scheduleHideControls();
    } else {
      _hideControlsTimer?.cancel();
    }
  }

  Future<void> _togglePlayback() async {
    if (_locked || !_controller.value.isInitialized) return;
    if (_controller.value.isPlaying) {
      await _controller.pause();
    } else {
      await _controller.play();
      _scheduleHideControls();
    }
    if (mounted) {
      _lastIsPlaying = _controller.value.isPlaying;
      setState(() {});
    }
  }

  Future<void> _seekBy(Duration amount) async {
    if (_locked || !_controller.value.isInitialized) return;
    final value = _controller.value;
    final target = value.position + amount;
    final clamped = target < Duration.zero
        ? Duration.zero
        : target > value.duration
            ? value.duration
            : target;
    await _controller.seekTo(clamped);
    setState(() {
      _seekFeedback =
          amount.inSeconds > 0 ? '+10 seconds' : '−10 seconds';
      _controlsVisible = true;
    });
    _feedbackTimer?.cancel();
    _feedbackTimer = Timer(const Duration(milliseconds: 850), () {
      if (mounted) setState(() => _seekFeedback = null);
    });
    _scheduleHideControls();
  }

  void _handleDoubleTap() {
    if (_locked || _doubleTapX == null || _playerWidth <= 0) return;
    final isForward = _doubleTapX! >= _playerWidth / 2;
    _seekBy(Duration(seconds: isForward ? 10 : -10));
  }

  Future<void> _goPrevious() async {
    if (!_canPrevious || _switching || _locked) return;
    final target = _activeQueueIndex - 1;
    if (_usingLocalQueue) {
      await _switchToLocalVideo(target);
    } else {
      await _switchToMovie(target);
    }
  }

  Future<void> _goNext() async {
    if (!_canNext || _switching || _locked) return;
    final target = _activeQueueIndex + 1;
    if (_usingLocalQueue) {
      await _switchToLocalVideo(target);
    } else {
      await _switchToMovie(target);
    }
  }

  Future<void> _switchToLocalVideo(int index) async {
    if (index < 0 || index >= widget.localQueue.length || _switching) return;
    setState(() => _switching = true);
    VideoPlayerController? candidate;
    var previousPaused = false;
    final previous = _controller;
    try {
      final video = widget.localQueue[index];
      candidate = VideoPlayerController.file(video.file);
      await candidate.initialize();
      if (!mounted) {
        await candidate.dispose();
        return;
      }

      await previous.pause();
      previousPaused = true;
      await candidate.play();
      await _applyConfiguredVolume(candidate, showError: true);
      previous.removeListener(_handleControllerChanged);
      setState(() {
        _controller = candidate!;
        _activeLocalQueueIndex = index;
        _currentMedia = null;
        _initialization = Future<void>.value();
        _error = null;
        _switching = false;
        _controlsVisible = true;
        _endHandled = false;
        _lastIsPlaying = _controller.value.isPlaying;
      });
      _controller.addListener(_handleControllerChanged);
      try {
        await previous.dispose();
      } catch (_) {}
      _scheduleHideControls();
    } catch (error) {
      if (candidate != null) {
        try {
          await candidate.dispose();
        } catch (_) {}
      }
      if (previousPaused && mounted) {
        try {
          await previous.play();
        } catch (_) {}
      }
      if (mounted) {
        setState(() => _switching = false);
        _showPlayerMessage(
          'Could not play ${widget.localQueue[index].title}. The file may be unsupported.',
        );
      }
    }
  }

  Future<void> _switchToMovie(int index) async {
    if (index < 0 || index >= widget.movieQueue.length || _switching) return;
    setState(() => _switching = true);
    VideoPlayerController? candidate;
    var previousPaused = false;
    final previous = _controller;
    try {
      // Every remote queue change goes through the same rights, territory,
      // entitlement and secure-URL checks used by Watch now.
      final authorized = await widget.movieQueue[index].authorize();
      candidate = VideoPlayerController.networkUrl(Uri.parse(authorized.url));
      await candidate.initialize();
      if (!mounted) {
        await candidate.dispose();
        return;
      }

      await previous.pause();
      previousPaused = true;
      await candidate.play();
      await _applyConfiguredVolume(candidate, showError: true);
      previous.removeListener(_handleControllerChanged);
      setState(() {
        _controller = candidate!;
        _activeMovieQueueIndex = index;
        _currentMedia = authorized;
        _initialization = Future<void>.value();
        _error = null;
        _switching = false;
        _controlsVisible = true;
        _endHandled = false;
        _lastIsPlaying = _controller.value.isPlaying;
      });
      _controller.addListener(_handleControllerChanged);
      try {
        await previous.dispose();
      } catch (_) {}
      _scheduleHideControls();
    } catch (error) {
      if (candidate != null) {
        try {
          await candidate.dispose();
        } catch (_) {}
      }
      if (previousPaused && mounted) {
        try {
          await previous.play();
        } catch (_) {}
      }
      if (mounted) {
        setState(() => _switching = false);
        _showPlayerMessage(error.toString());
      }
    }
  }

  Future<void> _toggleRotation() async {
    _landscape = !_landscape;
    try {
      await SystemChrome.setPreferredOrientations(
        _landscape
            ? const <DeviceOrientation>[
                DeviceOrientation.landscapeLeft,
                DeviceOrientation.landscapeRight,
              ]
            : const <DeviceOrientation>[DeviceOrientation.portraitUp],
      );
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      if (mounted) setState(() {});
    } catch (_) {
      _showPlayerMessage('Screen rotation could not be changed.');
    }
  }

  void _toggleLock() {
    _hideControlsTimer?.cancel();
    setState(() {
      _locked = !_locked;
      _controlsVisible = !_locked;
    });
    if (!_locked) _scheduleHideControls();
  }

  String _clock(Duration value) {
    final hours = value.inHours;
    final minutes = value.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = value.inSeconds.remainder(60).toString().padLeft(2, '0');
    return hours > 0 ? '$hours:$minutes:$seconds' : '$minutes:$seconds';
  }

  Widget _sideSlider({
    required IconData icon,
    required double value,
    required ValueChanged<double> onChanged,
    required String label,
    double maxValue = 1.0,
  }) {
    return SizedBox(
      width: 48,
      height: 156,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Tooltip(
            message: label,
            child: Icon(icon, color: Colors.white, size: 19),
          ),
          const SizedBox(height: 3),
          Text(
            '${(value * 100).round()}%',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 9,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          Expanded(
            child: RotatedBox(
              quarterTurns: 3,
              child: SizedBox(
                width: 116,
                child: Slider(
                  value: value.clamp(0.0, maxValue).toDouble(),
                  min: 0,
                  max: maxValue,
                  onChanged: onChanged,
                  activeColor: PaxiColors.gold,
                  inactiveColor: Colors.white38,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopControls() {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[Colors.black87, Colors.transparent],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Back',
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                ),
                Expanded(
                  child: Text(
                    _pageTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: _landscape ? 'Rotate portrait' : 'Rotate landscape',
                  onPressed: _toggleRotation,
                  icon: const Icon(
                    Icons.screen_rotation_rounded,
                    color: Colors.white,
                  ),
                ),
                IconButton(
                  tooltip: 'Lock player controls',
                  onPressed: _toggleLock,
                  icon: const Icon(Icons.lock_outline_rounded, color: Colors.white),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomControls() {
    final value = _controller.value;
    final queuePosition = '${_activeQueueIndex + 1} / $_queueLength';
    return Positioned(
      left: 8,
      right: 8,
      bottom: 8,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: <Color>[Colors.black87, Colors.transparent],
          ),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    tooltip: 'Previous title',
                    onPressed: _canPrevious && !_switching ? _goPrevious : null,
                    icon: Icon(
                      Icons.skip_previous_rounded,
                      color: _canPrevious ? Colors.white : Colors.white38,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Back 10 seconds',
                    onPressed: _switching
                        ? null
                        : () => _seekBy(const Duration(seconds: -10)),
                    icon: const Icon(
                      Icons.replay_10_rounded,
                      color: Colors.white,
                      size: 30,
                    ),
                  ),
                  const SizedBox(width: 14),
                  IconButton.filled(
                    tooltip: value.isPlaying ? 'Pause' : 'Play',
                    onPressed: _switching ? null : _togglePlayback,
                    style: IconButton.styleFrom(
                      backgroundColor: PaxiColors.gold,
                      foregroundColor: Colors.black,
                      fixedSize: const Size(54, 54),
                    ),
                    icon: Icon(
                      value.isPlaying
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      size: 31,
                    ),
                  ),
                  const SizedBox(width: 14),
                  IconButton(
                    tooltip: 'Forward 10 seconds',
                    onPressed: _switching
                        ? null
                        : () => _seekBy(const Duration(seconds: 10)),
                    icon: const Icon(
                      Icons.forward_10_rounded,
                      color: Colors.white,
                      size: 30,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Next title',
                    onPressed: _canNext && !_switching ? _goNext : null,
                    icon: Icon(
                      Icons.skip_next_rounded,
                      color: _canNext ? Colors.white : Colors.white38,
                    ),
                  ),
                ],
              ),
              if (_queueLength > 1)
                Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Text(
                    queuePosition,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    Text(
                      _clock(value.position),
                      style: const TextStyle(color: Colors.white, fontSize: 11),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 18,
                        child: VideoProgressIndicator(
                          _controller,
                          allowScrubbing: true,
                          colors: const VideoProgressColors(
                            playedColor: PaxiColors.gold,
                            bufferedColor: Colors.white54,
                            backgroundColor: Colors.white24,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      _clock(value.duration),
                      style: const TextStyle(color: Colors.white, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            )
          : FutureBuilder<void>(
              future: _initialization,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(
                    child: CircularProgressIndicator(color: PaxiColors.gold),
                  );
                }
                if (!_controller.value.isInitialized) {
                  return const Center(
                    child: Text(
                      'Video is unavailable.',
                      style: TextStyle(color: Colors.white),
                    ),
                  );
                }
                return Center(
                  child: AspectRatio(
                    aspectRatio: _controller.value.aspectRatio,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        _playerWidth = constraints.maxWidth;
                        final playerSize = constraints.biggest;
                        return GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: _toggleControls,
                          onVerticalDragStart: (details) =>
                              _handleVerticalDragStart(details, playerSize),
                          onVerticalDragUpdate: (details) =>
                              _handleVerticalDragUpdate(details, playerSize),
                          onVerticalDragEnd: (_) => _handleVerticalDragEnd(),
                          onVerticalDragCancel: _handleVerticalDragEnd,
                          onDoubleTapDown: (details) {
                            _doubleTapX = details.localPosition.dx;
                          },
                          onDoubleTap: _handleDoubleTap,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              VideoPlayer(_controller),
                              if (_levelFeedback != null)
                                Positioned(
                                  top: 66,
                                  left: 0,
                                  right: 0,
                                  child: Center(
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(alpha: 0.68),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 8,
                                        ),
                                        child: Text(
                                          _levelFeedback!,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              if (_seekFeedback != null)
                                Center(
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: Colors.black54,
                                      borderRadius: BorderRadius.circular(28),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 18,
                                        vertical: 12,
                                      ),
                                      child: Text(
                                        _seekFeedback!,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              if (_switching)
                                const Center(
                                  child: CircularProgressIndicator(
                                    color: PaxiColors.gold,
                                  ),
                                ),
                              if (_controlsVisible && !_locked) ...[
                                Positioned(
                                  left: 6,
                                  top: 0,
                                  bottom: 64,
                                  child: Center(
                                    child: _sideSlider(
                                      icon: _volume == 0
                                          ? Icons.volume_off_rounded
                                          : Icons.volume_up_rounded,
                                      value: _volume,
                                      onChanged: _setVolume,
                                      label: 'Video volume · swipe left side · max 200%',
                                      maxValue: Platform.isAndroid ? 2.0 : 1.0,
                                    ),
                                  ),
                                ),
                                if (Platform.isAndroid)
                                  Positioned(
                                    right: 6,
                                    top: 0,
                                    bottom: 64,
                                    child: Center(
                                      child: _sideSlider(
                                        icon: Icons.brightness_6_rounded,
                                        value: _brightness,
                                        onChanged: _setBrightness,
                                        label: 'Screen brightness',
                                      ),
                                    ),
                                  ),
                                _buildTopControls(),
                                _buildBottomControls(),
                              ],
                              if (_locked)
                                Center(
                                  child: IconButton.filled(
                                    tooltip: 'Unlock player controls',
                                    onPressed: _toggleLock,
                                    style: IconButton.styleFrom(
                                      backgroundColor: Colors.black87,
                                      foregroundColor: Colors.white,
                                      fixedSize: const Size(58, 58),
                                    ),
                                    icon: const Icon(
                                      Icons.lock_open_rounded,
                                      size: 28,
                                    ),
                                  ),
                                ),
                              if (!_locked && !_controlsVisible)
                                Positioned(
                                  top: 10,
                                  right: 10,
                                  child: IconButton(
                                    tooltip: 'Show player controls',
                                    onPressed: _toggleControls,
                                    icon: const Icon(
                                      Icons.more_horiz,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(color: PaxiColors.cardAlt, borderRadius: BorderRadius.circular(8)),
    child: Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
  );
}
