import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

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
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = widget.localFile != null
        ? VideoPlayerController.file(widget.localFile!)
        : VideoPlayerController.networkUrl(Uri.parse(widget.media!.url));
    _initialization = _controller.initialize().then((_) {
      if (mounted) {
        setState(() {});
      }
      return _controller.play();
    }).catchError((Object error) {
      if (mounted) {
        setState(() => _error = widget.localFile != null
            ? 'This saved video could not be opened. The file may be damaged.'
            : 'This video could not be played. Check your connection and try again.');
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String get _pageTitle => widget.isPreview
      ? 'Preview'
      : widget.media?.title ?? widget.title ?? 'Offline playback';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_pageTitle)),
      backgroundColor: Colors.black,
      body: Center(
        child: _error != null
            ? Padding(
                padding: const EdgeInsets.all(24),
                child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white)),
              )
            : FutureBuilder<void>(
                future: _initialization,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const CircularProgressIndicator(color: PaxiColors.gold);
                  }
                  if (!_controller.value.isInitialized) {
                    return const Text('Video is unavailable.', style: TextStyle(color: Colors.white));
                  }
                  return GestureDetector(
                    onTap: () => setState(() {
                      _controller.value.isPlaying ? _controller.pause() : _controller.play();
                    }),
                    child: AspectRatio(
                      aspectRatio: _controller.value.aspectRatio,
                      child: Stack(alignment: Alignment.center, children: [
                        VideoPlayer(_controller),
                        if (!_controller.value.isPlaying)
                          const Icon(Icons.play_circle_fill_rounded, size: 64, color: Colors.white),
                        Positioned(
                          left: 12, right: 12, bottom: 10,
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
                      ]),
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
    decoration: BoxDecoration(color: PaxiColors.cardAlt, borderRadius: BorderRadius.circular(8)),
    child: Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
  );
}
