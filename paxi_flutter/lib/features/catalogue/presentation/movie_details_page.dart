import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:screen_brightness/screen_brightness.dart';

import '../../../core/theme/paxi_theme.dart';
import '../../../core/widgets/paxi_components.dart';
import '../data/content_access_repository.dart';
import '../data/movie_social_repository.dart';
import '../domain/movie.dart';
import '../../../app/app_providers.dart';

class MovieDetailsPage extends ConsumerStatefulWidget {
  const MovieDetailsPage({required this.movie, super.key});
  final Movie movie;

  @override
  ConsumerState<MovieDetailsPage> createState() => _MovieDetailsPageState();
}

class _MovieDetailsPageState extends ConsumerState<MovieDetailsPage> {
  bool _working = false;
  bool _socialLoading = true;
  bool _socialBusy = false;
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
    if (_socialBusy || _socialSummary == null) return;
    final client = ref.read(supabaseClientProvider);
    if (client == null || client.auth.currentSession == null) {
      _showMessage('Sign in to like this movie.');
      return;
    }

    setState(() => _socialBusy = true);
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
        setState(() => _socialBusy = false);
      }
    }
  }

  Future<void> _submitComment() async {
    if (_socialBusy) return;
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

    setState(() => _socialBusy = true);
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
        setState(() => _socialBusy = false);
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
            Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton.tonalIcon(
                  onPressed: _socialBusy ? null : _toggleLike,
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
            TextField(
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
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: _socialBusy ? null : _submitComment,
                icon: _socialBusy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send_rounded, size: 17),
                label: const Text('Post comment'),
              ),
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
        throw const ContentAccessException('Connect and sign in to your PAXI account first.');
      }
      final repository = ContentAccessRepository(client);
      final media = preview
          ? await repository.authorizePreview(
              movieId: widget.movie.id,
              assetId: widget.movie.previewAssetId!,
              title: widget.movie.title,
            )
          : await repository.authorizeStream(widget.movie.id, widget.movie.title);
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => PaxiVideoPlayerPage(media: media, isPreview: preview),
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

  @override
  Widget build(BuildContext context) {
    final movie = widget.movie;
    return Scaffold(
      appBar: AppBar(title: const Text('Movie details')),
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
          if (movie.previewAssetId?.isNotEmpty == true) ...[
            const SizedBox(height: 9),
            OutlinedButton.icon(
              onPressed: _working ? null : () => _watch(preview: true),
              icon: const Icon(Icons.visibility_outlined),
              label: const Text('Watch preview'),
            ),
          ],
          if (movie.hasDownloadAsset) ...[
            const SizedBox(height: 9),
            OutlinedButton.icon(
              onPressed: _working ? null : _download,
              icon: const Icon(Icons.download_outlined),
              label: const Text('Download for offline'),
            ),
          ],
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

class PaxiVideoPlayerPage extends StatefulWidget {
  const PaxiVideoPlayerPage({
    this.media,
    this.localFile,
    this.title,
    required this.isPreview,
    super.key,
  }) : assert(media != null || localFile != null);

  final AuthorizedMedia? media;
  final File? localFile;
  final String? title;
  final bool isPreview;

  @override
  State<PaxiVideoPlayerPage> createState() => _PaxiVideoPlayerPageState();
}

enum _PlayerSideControl { brightness, volume }

class _PaxiVideoPlayerPageState extends State<PaxiVideoPlayerPage> {
  late final Player _player;
  late final VideoController _videoController;
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  Timer? _controlsTimer;
  Timer? _sideHudTimer;

  String? _error;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  Duration _seekPreview = Duration.zero;
  double _volume = 100;
  double _brightness = 1;
  double _gestureStartValue = 0;
  double _horizontalDragTotal = 0;
  double _doubleTapX = 0;
  double _volumeMaximum = 100;
  bool _isPlaying = false;
  bool _isBuffering = true;
  bool _isFullscreen = true;
  bool _rotationLocked = false;
  bool _brightnessAvailable = true;
  bool _brightnessChanged = false;
  bool _controlsVisible = true;
  bool _seeking = false;
  _PlayerSideControl? _activeSideControl;
  _PlayerSideControl? _gestureSideControl;

  @override
  void initState() {
    super.initState();
    _player = Player(
      configuration: const PlayerConfiguration(
        title: 'PAXI Movie',
        bufferSize: 64 * 1024 * 1024,
      ),
    );
    _videoController = VideoController(_player);
    _listenToPlayer();
    unawaited(_initializePlayer());
    unawaited(_loadBrightness());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_applyFullscreen(true));
    });
  }

  void _listenToPlayer() {
    _subscriptions.addAll([
      _player.stream.position.listen((value) {
        if (!mounted || _seeking) return;
        setState(() => _position = value);
      }),
      _player.stream.duration.listen((value) {
        if (mounted) setState(() => _duration = value);
      }),
      _player.stream.playing.listen((value) {
        if (!mounted) return;
        setState(() => _isPlaying = value);
        if (value) {
          _scheduleControlsHide();
        } else {
          _controlsTimer?.cancel();
          setState(() => _controlsVisible = true);
        }
      }),
      _player.stream.buffering.listen((value) {
        if (mounted) setState(() => _isBuffering = value);
      }),
      _player.stream.error.listen((value) {
        if (mounted && value.trim().isNotEmpty) {
          setState(() => _error = 'Playback error: ' + value);
        }
      }),
    ]);
  }

  Future<void> _initializePlayer() async {
    try {
      await _player.waitForPlayerInitialization;
      final platformPlayer = _player.platform;
      if (platformPlayer is NativePlayer) {
        await platformPlayer.setProperty('volume-max', '300');
        _volumeMaximum = 300;
      } else {
        _volumeMaximum = 100;
      }
      await _player.setVolume(_volume);
      final source = widget.localFile != null
          ? Uri.file(widget.localFile!.path).toString()
          : widget.media!.url;
      await _player.open(Media(source));
      if (mounted) {
        setState(() {
          _isBuffering = false;
          _error = null;
        });
        _scheduleControlsHide();
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = widget.localFile != null
              ? 'This video could not be opened. Check that the file is still available and supported.'
              : 'PAXI could not start this stream. Check your connection and try again.';
          _isBuffering = false;
        });
      }
    }
  }

  Future<void> _loadBrightness() async {
    try {
      final value = await ScreenBrightness.instance.application;
      if (mounted) {
        setState(() => _brightness = value.clamp(0.05, 1.0).toDouble());
      }
    } catch (_) {
      if (mounted) setState(() => _brightnessAvailable = false);
    }
  }

  Future<void> _setBrightness(double value) async {
    final next = value.clamp(0.05, 1.0).toDouble();
    if (mounted) setState(() => _brightness = next);
    try {
      await ScreenBrightness.instance.setApplicationScreenBrightness(next);
      _brightnessChanged = true;
      _showSideControl(_PlayerSideControl.brightness);
    } catch (_) {
      if (mounted) {
        setState(() => _brightnessAvailable = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Screen brightness control is unavailable on this device.')),
        );
      }
    }
  }

  Future<void> _setVolume(double value) async {
    final next = value.clamp(0.0, _volumeMaximum).toDouble();
    if (mounted) setState(() => _volume = next);
    try {
      await _player.setVolume(next);
      _showSideControl(_PlayerSideControl.volume);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Video volume could not be changed.')),
        );
      }
    }
  }

  Future<void> _restoreBrightness() async {
    if (!_brightnessChanged) return;
    try {
      await ScreenBrightness.instance.resetApplicationScreenBrightness();
    } catch (_) {
      // Restore failure must not interrupt player cleanup.
    }
  }

  void _scheduleControlsHide() {
    _controlsTimer?.cancel();
    if (!_isPlaying || _activeSideControl != null) return;
    _controlsTimer = Timer(const Duration(seconds: 5), () {
      if (mounted && _isPlaying && _activeSideControl == null) {
        setState(() => _controlsVisible = false);
      }
    });
  }

  void _showMainControls() {
    _sideHudTimer?.cancel();
    setState(() {
      _activeSideControl = null;
      _controlsVisible = true;
    });
    _scheduleControlsHide();
  }

  void _toggleMainControls() {
    if (_controlsVisible && _activeSideControl == null) {
      _controlsTimer?.cancel();
      setState(() => _controlsVisible = false);
    } else {
      _showMainControls();
    }
  }

  void _showSideControl(_PlayerSideControl side) {
    _controlsTimer?.cancel();
    _sideHudTimer?.cancel();
    if (!mounted) return;
    setState(() {
      _activeSideControl = side;
      _controlsVisible = false;
    });
    _sideHudTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() => _activeSideControl = null);
        _scheduleControlsHide();
      }
    });
  }

  Duration _boundedDuration(Duration value) {
    if (value < Duration.zero) return Duration.zero;
    if (_duration > Duration.zero && value > _duration) return _duration;
    return value;
  }

  Future<void> _seekBy(int seconds) async {
    final target = _boundedDuration(_position + Duration(seconds: seconds));
    try {
      await _player.seek(target);
      if (mounted) {
        setState(() {
          _position = target;
          _seekPreview = target;
        });
      }
      _showMainControls();
    } catch (_) {
      // A seek can fail while a network source is still being prepared.
    }
  }

  Future<void> _seekTo(Duration target) async {
    final clamped = _boundedDuration(target);
    try {
      await _player.seek(clamped);
      if (mounted) setState(() => _position = clamped);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('This video cannot seek at the moment.')),
        );
      }
    }
  }

  Future<void> _togglePlayback() async {
    try {
      await _player.playOrPause();
      _showMainControls();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Playback could not be changed.')),
        );
      }
    }
  }

  Future<void> _applyFullscreen(bool enabled) async {
    if (!mounted) return;
    setState(() => _isFullscreen = enabled);
    if (enabled) {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    await SystemChrome.setPreferredOrientations(
      _rotationLocked
          ? _lockedOrientations()
          : const [
              DeviceOrientation.portraitUp,
              DeviceOrientation.landscapeLeft,
              DeviceOrientation.landscapeRight,
            ],
    );
    _showMainControls();
  }

  List<DeviceOrientation> _lockedOrientations() {
    final orientation = MediaQuery.of(context).orientation;
    return orientation == Orientation.portrait
        ? const [DeviceOrientation.portraitUp]
        : const [
            DeviceOrientation.landscapeLeft,
            DeviceOrientation.landscapeRight,
          ];
  }

  Future<void> _toggleRotationLock() async {
    final next = !_rotationLocked;
    setState(() => _rotationLocked = next);
    await SystemChrome.setPreferredOrientations(
      next
          ? _lockedOrientations()
          : const [
              DeviceOrientation.portraitUp,
              DeviceOrientation.landscapeLeft,
              DeviceOrientation.landscapeRight,
            ],
    );
    _showMainControls();
  }

  void _handleTapUp(TapUpDetails details, double width) {
    final fraction = details.localPosition.dx / width;
    if (fraction <= 0.34) {
      if (_brightnessAvailable) {
        _showSideControl(_PlayerSideControl.brightness);
      }
    } else if (fraction >= 0.66) {
      _showSideControl(_PlayerSideControl.volume);
    } else {
      _toggleMainControls();
    }
  }

  void _handleDoubleTap() {
    final width = MediaQuery.sizeOf(context).width;
    final fraction = width <= 0 ? 0.5 : _doubleTapX / width;
    if (fraction <= 0.34) {
      _seekBy(-10);
    } else {
      _seekBy(10);
    }
  }

  void _handleVerticalDragStart(DragStartDetails details, double width) {
    final fraction = details.localPosition.dx / width;
    _gestureSideControl = fraction <= 0.5
        ? _PlayerSideControl.brightness
        : _PlayerSideControl.volume;
    _gestureStartValue = _gestureSideControl == _PlayerSideControl.brightness
        ? _brightness
        : _volume;
    if (_gestureSideControl == _PlayerSideControl.brightness &&
        !_brightnessAvailable) {
      _gestureSideControl = null;
      return;
    }
    _showSideControl(_gestureSideControl!);
  }

  void _handleVerticalDragUpdate(DragUpdateDetails details) {
    final side = _gestureSideControl;
    if (side == null) return;
    const dragRange = 260.0;
    final delta = -details.delta.dy / dragRange;
    if (side == _PlayerSideControl.brightness) {
      unawaited(_setBrightness(_gestureStartValue + delta));
    } else {
      unawaited(_setVolume(_gestureStartValue + delta * _volumeMaximum));
    }
  }

  void _handleHorizontalDragStart(DragStartDetails details) {
    _controlsTimer?.cancel();
    _sideHudTimer?.cancel();
    _horizontalDragTotal = 0;
    _seekPreview = _position;
    _seeking = true;
    setState(() {
      _activeSideControl = null;
      _controlsVisible = true;
    });
  }

  void _handleHorizontalDragUpdate(DragUpdateDetails details, double width) {
    if (width <= 0 || _duration <= Duration.zero) return;
    _horizontalDragTotal += details.delta.dx;
    final deltaSeconds = (_horizontalDragTotal / width) * 120;
    final raw = _position + Duration(milliseconds: (deltaSeconds * 1000).round());
    setState(() => _seekPreview = _boundedDuration(raw));
  }

  Future<void> _handleHorizontalDragEnd() async {
    final target = _seekPreview;
    _seeking = false;
    await _seekTo(target);
    _scheduleControlsHide();
  }

  String _formatTime(Duration duration) {
    final seconds = duration.inSeconds.clamp(0, 1 << 30);
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final remaining = seconds % 60;
    final mm = minutes.toString().padLeft(2, '0');
    final ss = remaining.toString().padLeft(2, '0');
    if (hours > 0) {
      return hours.toString().padLeft(2, '0') + ':' + mm + ':' + ss;
    }
    return mm + ':' + ss;
  }

  Widget _buildSideControl(_PlayerSideControl side) {
    final isBrightness = side == _PlayerSideControl.brightness;
    final value = isBrightness ? _brightness : _volume;
    final maximum = isBrightness ? 1.0 : _volumeMaximum;
    final minimum = isBrightness ? 0.05 : 0.0;
    return Container(
      width: 66,
      padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 5),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.82),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: Colors.white24),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isBrightness
                ? Icons.brightness_6_rounded
                : value == 0
                    ? Icons.volume_off_rounded
                    : Icons.volume_up_rounded,
            color: Colors.white,
            size: 20,
          ),
          const SizedBox(height: 6),
          Text(
            isBrightness ? 'BRIGHT' : 'VOLUME',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 9,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.35,
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: 44,
            height: 130,
            child: RotatedBox(
              quarterTurns: 3,
              child: SizedBox(
                width: 130,
                height: 44,
                child: Slider(
                  value: value.clamp(minimum, maximum).toDouble(),
                  min: minimum,
                  max: maximum,
                  activeColor: PaxiColors.gold,
                  inactiveColor: Colors.white30,
                  onChanged: isBrightness ? _setBrightness : _setVolume,
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            (value * 100).round().toString() + '%',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          if (!isBrightness && value > 100)
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text(
                'BOOST',
                style: TextStyle(
                  color: PaxiColors.gold,
                  fontSize: 8,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _controlsTimer?.cancel();
    _sideHudTimer?.cancel();
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    unawaited(_restoreBrightness());
    unawaited(_player.dispose());
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]);
    super.dispose();
  }

  String get _pageTitle => widget.isPreview
      ? 'Preview'
      : widget.media?.title ?? widget.title ?? 'Offline playback';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: _isFullscreen
          ? null
          : AppBar(
              title: Text(_pageTitle),
              actions: [
                IconButton(
                  tooltip: _rotationLocked ? 'Unlock rotation' : 'Lock rotation',
                  onPressed: _toggleRotationLock,
                  icon: Icon(
                    _rotationLocked
                        ? Icons.screen_lock_rotation_rounded
                        : Icons.screen_rotation_rounded,
                  ),
                ),
                IconButton(
                  tooltip: 'Enter full screen',
                  onPressed: () => _applyFullscreen(true),
                  icon: const Icon(Icons.fullscreen_rounded),
                ),
              ],
            ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          return Stack(
            fit: StackFit.expand,
            children: [
              Video(
                controller: _videoController,
                fit: BoxFit.contain,
                fill: Colors.black,
                controls: NoVideoControls,
                wakelock: true,
                pauseUponEnteringBackgroundMode: true,
              ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (details) => _handleTapUp(details, width),
                onDoubleTapDown: (details) {
                  _doubleTapX = details.localPosition.dx;
                },
                onDoubleTap: _handleDoubleTap,
                onVerticalDragStart: (details) =>
                    _handleVerticalDragStart(details, width),
                onVerticalDragUpdate: _handleVerticalDragUpdate,
                onVerticalDragEnd: (_) => _gestureSideControl = null,
                onHorizontalDragStart: _handleHorizontalDragStart,
                onHorizontalDragUpdate: (details) =>
                    _handleHorizontalDragUpdate(details, width),
                onHorizontalDragEnd: (_) =>
                    unawaited(_handleHorizontalDragEnd()),
                child: const SizedBox.expand(),
              ),
              if (_isBuffering)
                const Center(
                  child: CircularProgressIndicator(
                    color: PaxiColors.gold,
                    strokeWidth: 2.5,
                  ),
                ),
              if (_error != null)
                Center(
                  child: Container(
                    margin: const EdgeInsets.all(28),
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.82),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.play_disabled_rounded,
                          color: Colors.white70,
                          size: 34,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white, height: 1.45),
                        ),
                        const SizedBox(height: 14),
                        OutlinedButton.icon(
                          onPressed: () => Navigator.of(context).maybePop(),
                          icon: const Icon(Icons.arrow_back_rounded),
                          label: const Text('Go back'),
                        ),
                      ],
                    ),
                  ),
                ),
              if (_activeSideControl != null && _error == null)
                Positioned(
                  left: _activeSideControl == _PlayerSideControl.brightness ? 14 : null,
                  right: _activeSideControl == _PlayerSideControl.volume ? 14 : null,
                  top: 0,
                  bottom: 0,
                  child: Center(child: _buildSideControl(_activeSideControl!)),
                ),
              if (_controlsVisible && _error == null)
                Positioned.fill(
                  child: IgnorePointer(
                    ignoring: false,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.72),
                            Colors.transparent,
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.82),
                          ],
                          stops: const [0, 0.28, 0.55, 1],
                        ),
                      ),
                      child: Column(
                        children: [
                          SafeArea(
                            bottom: false,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(8, 3, 8, 0),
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
                                    tooltip: _rotationLocked ? 'Unlock rotation' : 'Lock rotation',
                                    onPressed: _toggleRotationLock,
                                    icon: Icon(
                                      _rotationLocked
                                          ? Icons.screen_lock_rotation_rounded
                                          : Icons.screen_rotation_rounded,
                                      color: Colors.white,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: _isFullscreen ? 'Exit full screen' : 'Enter full screen',
                                    onPressed: () => _applyFullscreen(!_isFullscreen),
                                    icon: Icon(
                                      _isFullscreen
                                          ? Icons.fullscreen_exit_rounded
                                          : Icons.fullscreen_rounded,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const Spacer(),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _SkipButton(
                                icon: Icons.replay_10_rounded,
                                label: '−10',
                                onTap: () => _seekBy(-10),
                              ),
                              const SizedBox(width: 24),
                              IconButton.filled(
                                onPressed: _togglePlayback,
                                style: IconButton.styleFrom(
                                  backgroundColor: Colors.black.withValues(alpha: 0.72),
                                  foregroundColor: Colors.white,
                                  minimumSize: const Size(66, 66),
                                ),
                                iconSize: 36,
                                icon: Icon(
                                  _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                ),
                              ),
                              const SizedBox(width: 24),
                              _SkipButton(
                                icon: Icons.forward_10_rounded,
                                label: '+10',
                                onTap: () => _seekBy(10),
                              ),
                            ],
                          ),
                          const Spacer(),
                          SafeArea(
                            top: false,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(17, 0, 17, 18),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        _formatTime(_seeking ? _seekPreview : _position),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontFeatures: [FontFeature.tabularFigures()],
                                        ),
                                      ),
                                      Expanded(
                                        child: Slider(
                                          value: (_seeking ? _seekPreview : _position)
                                              .inMilliseconds
                                              .toDouble()
                                              .clamp(
                                                0,
                                                _duration.inMilliseconds > 0
                                                    ? _duration.inMilliseconds.toDouble()
                                                    : 1,
                                              ),
                                          min: 0,
                                          max: _duration.inMilliseconds > 0
                                              ? _duration.inMilliseconds.toDouble()
                                              : 1,
                                          activeColor: PaxiColors.gold,
                                          inactiveColor: Colors.white38,
                                          thumbColor: PaxiColors.gold,
                                          onChangeStart: (_) {
                                            _controlsTimer?.cancel();
                                            setState(() => _seeking = true);
                                          },
                                          onChanged: (value) {
                                            setState(() {
                                              _seekPreview = Duration(milliseconds: value.round());
                                            });
                                          },
                                          onChangeEnd: (value) {
                                            setState(() => _seeking = false);
                                            unawaited(_seekTo(Duration(milliseconds: value.round())));
                                            _scheduleControlsHide();
                                          },
                                        ),
                                      ),
                                      Text(
                                        _formatTime(_duration),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontFeatures: [FontFeature.tabularFigures()],
                                        ),
                                      ),
                                    ],
                                  ),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        'Volume ' + _volume.round().toString() + '%',
                                        style: const TextStyle(color: Colors.white70, fontSize: 10),
                                      ),
                                      const Text(
                                        'Tap left: brightness  •  Tap right: volume',
                                        style: TextStyle(color: Colors.white70, fontSize: 10),
                                      ),
                                      Text(
                                        _rotationLocked ? 'ROTATION LOCKED' : '',
                                        style: const TextStyle(
                                          color: PaxiColors.gold,
                                          fontSize: 9,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _SkipButton extends StatelessWidget {
  const _SkipButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(40),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 31),
            const SizedBox(height: 1),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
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
        decoration: BoxDecoration(
          color: PaxiColors.cardAlt,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
        ),
      );
}
