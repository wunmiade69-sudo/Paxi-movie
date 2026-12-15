import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';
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

class _PaxiVideoPlayerPageState extends State<PaxiVideoPlayerPage> {
  late final VideoPlayerController _controller;
  Future<void>? _initialization;
  Timer? _controlsTimer;
  String? _error;
  double _volume = 1;
  double _brightness = 1;
  bool _brightnessAvailable = true;
  bool _brightnessChanged = false;
  bool _controlsVisible = true;

  @override
  void initState() {
    super.initState();
    _controller = widget.localFile != null
        ? VideoPlayerController.file(widget.localFile!)
        : VideoPlayerController.networkUrl(Uri.parse(widget.media!.url));

    _initialization = _controller.initialize().then((_) async {
      if (mounted) {
        setState(() {});
      }
      await _controller.play();
      _scheduleControlsHide();
    }).catchError((Object error) {
      if (mounted) {
        setState(() {
          _error = widget.localFile != null
              ? 'This saved video could not be opened. The file may be damaged.'
              : 'This video could not be played. Check your connection and try again.';
        });
      }
    });

    unawaited(_loadBrightness());
  }

  Future<void> _loadBrightness() async {
    try {
      final current = await ScreenBrightness.instance.application;
      if (mounted) {
        setState(() {
          _brightness = current.clamp(0.05, 1.0).toDouble();
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _brightnessAvailable = false);
      }
    }
  }

  void _scheduleControlsHide() {
    _controlsTimer?.cancel();
    if (_controller.value.isPlaying) {
      _controlsTimer = Timer(const Duration(seconds: 5), () {
        if (mounted) {
          setState(() => _controlsVisible = false);
        }
      });
    }
  }

  void _showControls() {
    if (!mounted) {
      return;
    }
    if (!_controlsVisible) {
      setState(() => _controlsVisible = true);
    }
    _scheduleControlsHide();
  }

  void _toggleControls() {
    if (_controlsVisible) {
      _controlsTimer?.cancel();
      setState(() => _controlsVisible = false);
    } else {
      _showControls();
    }
  }

  Future<void> _togglePlayback() async {
    if (!_controller.value.isInitialized) {
      return;
    }
    if (_controller.value.isPlaying) {
      await _controller.pause();
      _controlsTimer?.cancel();
    } else {
      await _controller.play();
      _scheduleControlsHide();
    }
    if (mounted) {
      setState(() => _controlsVisible = true);
    }
  }

  Future<void> _setVolume(double value) async {
    final next = value.clamp(0.0, 1.0).toDouble();
    setState(() => _volume = next);
    _showControls();
    try {
      await _controller.setVolume(next);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Video volume could not be changed.')),
        );
      }
    }
  }

  Future<void> _setBrightness(double value) async {
    final next = value.clamp(0.05, 1.0).toDouble();
    setState(() => _brightness = next);
    _showControls();
    try {
      await ScreenBrightness.instance.setApplicationScreenBrightness(next);
      _brightnessChanged = true;
    } catch (_) {
      if (mounted) {
        setState(() => _brightnessAvailable = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Screen brightness control is unavailable on this device.')),
        );
      }
    }
  }

  Future<void> _restoreBrightness() async {
    if (!_brightnessChanged) {
      return;
    }
    try {
      await ScreenBrightness.instance.resetApplicationScreenBrightness();
    } catch (_) {
      // The plugin also resets application brightness during its lifecycle
      // cleanup. A cleanup failure must not interrupt player disposal.
    }
  }

  @override
  void dispose() {
    _controlsTimer?.cancel();
    _controller.dispose();
    unawaited(_restoreBrightness());
    super.dispose();
  }

  String get _pageTitle => widget.isPreview
      ? 'Preview'
      : widget.media?.title ?? widget.title ?? 'Offline playback';

  Widget _buildSideControl({
    required IconData icon,
    required String label,
    required double value,
    required double minimum,
    required ValueChanged<double> onChanged,
  }) {
    return Container(
      width: 56,
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white24),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 18),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 9,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            width: 42,
            height: 112,
            child: RotatedBox(
              quarterTurns: 3,
              child: SizedBox(
                width: 112,
                height: 42,
                child: Slider(
                  value: value.clamp(minimum, 1.0).toDouble(),
                  min: minimum,
                  max: 1,
                  activeColor: PaxiColors.gold,
                  inactiveColor: Colors.white24,
                  onChanged: onChanged,
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${(value * 100).round()}%',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_pageTitle)),
      backgroundColor: Colors.black,
      body: Center(
        child: _error != null
            ? Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white),
                ),
              )
            : FutureBuilder<void>(
                future: _initialization,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const CircularProgressIndicator(
                      color: PaxiColors.gold,
                    );
                  }
                  if (!_controller.value.isInitialized) {
                    return const Text(
                      'Video is unavailable.',
                      style: TextStyle(color: Colors.white),
                    );
                  }
                  return SizedBox.expand(
                    child: Stack(
                      alignment: Alignment.center,
                    children: [
                      Positioned.fill(
                        child: Center(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: _toggleControls,
                            child: AspectRatio(
                              aspectRatio: _controller.value.aspectRatio,
                              child: VideoPlayer(_controller),
                            ),
                          ),
                        ),
                      ),
                      if (_controlsVisible) ...[
                        if (_brightnessAvailable)
                          Positioned(
                            left: 10,
                            top: 0,
                            bottom: 34,
                            child: Center(
                              child: _buildSideControl(
                                icon: Icons.brightness_6_rounded,
                                label: 'BRIGHT',
                                value: _brightness,
                                minimum: 0.05,
                                onChanged: _setBrightness,
                              ),
                            ),
                          ),
                        Positioned(
                          right: 10,
                          top: 0,
                          bottom: 34,
                          child: Center(
                            child: _buildSideControl(
                              icon: _volume == 0
                                  ? Icons.volume_off_rounded
                                  : Icons.volume_up_rounded,
                              label: 'VOLUME',
                              value: _volume,
                              minimum: 0,
                              onChanged: _setVolume,
                            ),
                          ),
                        ),
                        Center(
                          child: IconButton.filled(
                            onPressed: _togglePlayback,
                            style: IconButton.styleFrom(
                              backgroundColor: Colors.black.withValues(alpha: 0.68),
                              foregroundColor: Colors.white,
                              minimumSize: const Size(64, 64),
                            ),
                            iconSize: 36,
                            icon: Icon(
                              _controller.value.isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                            ),
                          ),
                        ),
                        Positioned(
                          left: 72,
                          right: 72,
                          bottom: 18,
                          child: VideoProgressIndicator(
                            _controller,
                            allowScrubbing: true,
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            colors: const VideoProgressColors(
                              playedColor: PaxiColors.gold,
                              bufferedColor: Colors.white54,
                              backgroundColor: Colors.white24,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  );
                },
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
