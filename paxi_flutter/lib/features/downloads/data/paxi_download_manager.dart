import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:background_downloader/background_downloader.dart';

import '../../catalogue/domain/movie.dart';
import 'download_repository.dart';

class PaxiDownloadEntry {
  const PaxiDownloadEntry({
    required this.taskId,
    required this.movieId,
    required this.title,
    required this.requestId,
    required this.ownerUserId,
    required this.status,
    required this.progress,
    required this.filename,
    this.contentLength,
    this.error,
    this.completionPending = false,
    this.failurePending = false,
  });

  final String taskId;
  final String movieId;
  final String title;
  final String requestId;
  final String ownerUserId;
  final TaskStatus status;
  final double? progress;
  final String filename;
  final int? contentLength;
  final String? error;
  final bool completionPending;
  final bool failurePending;

  bool get isActive =>
      status == TaskStatus.enqueued ||
      status == TaskStatus.running ||
      status == TaskStatus.waitingToRetry;

  bool get isPaused => status == TaskStatus.paused;

  bool get isComplete => status == TaskStatus.complete;

  bool get canRetry =>
      status == TaskStatus.failed || status == TaskStatus.notFound;

  String get statusLabel {
    if (completionPending) return 'Saved · confirming with PAXI';
    if (failurePending) return 'Interrupted · confirming with PAXI';
    return switch (status) {
      TaskStatus.enqueued => 'Waiting to download',
      TaskStatus.running => 'Downloading',
      TaskStatus.waitingToRetry => 'Retrying connection',
      TaskStatus.paused => 'Paused',
      TaskStatus.complete => 'Downloaded',
      TaskStatus.notFound => 'Movie file not found',
      TaskStatus.failed => 'Download interrupted',
      TaskStatus.canceled => 'Canceled',
    };
  }
}

class PaxiDownloadManager {
  PaxiDownloadManager._();

  static final PaxiDownloadManager instance = PaxiDownloadManager._();
  static const String _group = 'paxi-movie-downloads';

  final StreamController<void> _updates = StreamController<void>.broadcast();
  final Map<String, Transfer> _transfers = <String, Transfer>{};
  final Set<String> _attached = <String>{};
  final Set<String> _finalizing = <String>{};
  final Set<String> _completedReceipts = <String>{};
  final Set<String> _failureReceipts = <String>{};
  final Map<String, String> _errors = <String, String>{};

  DownloadRepository? _repository;
  Future<void>? _initializing;
  bool _initialized = false;
  String? _initializationError;

  bool get isInitialized => _initialized;
  String? get initializationError => _initializationError;

  Future<void> initialize(DownloadRepository? repository) async {
    _repository = repository;
    if (_initialized) return;

    final pending = _initializing;
    if (pending != null) {
      await pending;
      return;
    }

    final future = _initializeInternal();
    _initializing = future;
    try {
      await future;
    } finally {
      _initializing = null;
    }
  }

  Future<void> _initializeInternal() async {
    try {
      await FileDownloader().start(autoCleanDatabase: false);
      FileDownloader().configureNotification(
        running: const TaskNotification('PAXI is downloading', '{filename}'),
        complete: const TaskNotification('PAXI download ready', '{filename}'),
        progressBar: true,
        tapOpensFile: false,
      );

      final restored = await FileDownloader().transfers.rehydrateFromDatabase(
        group: _group,
      );
      _initialized = true;

      for (final transfer in restored) {
        _attach(transfer);
      }
      for (final transfer in restored) {
        _processCurrentStatus(transfer);
      }
      _emit();
    } catch (error) {
      _initializationError = error.toString();
      _emit();
    }
  }

  Stream<List<PaxiDownloadEntry>> watchDownloads({
    required String? ownerUserId,
  }) async* {
    yield _snapshot(ownerUserId: ownerUserId);
    yield* _updates.stream.map(
      (_) => _snapshot(ownerUserId: ownerUserId),
    );
  }

  /// Re-check terminal transfers after sign-in/session restoration. A download
  /// receipt must be posted using the same account that created its request.
  void onSessionChanged() {
    for (final transfer in _transfers.values) {
      _processCurrentStatus(transfer);
    }
    _emit();
  }

  Future<void> startDownload(Movie movie) async {
    _ensureReady();

    if (!movie.hasDownloadAsset) {
      throw const DownloadServiceException(
        'Offline download is not available for this movie yet.',
      );
    }

    final repository = _requireRepository();
    final ownerUserId = repository.currentUserId;
    if (ownerUserId == null) {
      throw const DownloadServiceException(
        'Sign in to your PAXI account before downloading.',
      );
    }

    final alreadyQueued = _snapshot(ownerUserId: ownerUserId).any(
      (entry) =>
          entry.movieId == movie.id &&
          (entry.isActive ||
              entry.isPaused ||
              entry.completionPending ||
              entry.failurePending),
    );
    if (alreadyQueued) {
      throw const DownloadServiceException(
        'This movie is already in your PAXI download queue.',
      );
    }

    try {
      const permission = PermissionType.notifications;
      var status = await FileDownloader().permissions.status(permission);
      if (status != PermissionStatus.granted) {
        status = await FileDownloader().permissions.request(permission);
      }
    } catch (_) {
      // Notification permission is optional; it must not block file downloads.
    }

    final authorization = await repository.authorizeMovieDownload(movie.id);
    final task = _createTask(
      authorization: authorization,
      movieId: movie.id,
      title: movie.title,
      slug: movie.slug,
    );

    try {
      final transfer = await FileDownloader().transfers.start(task);
      _attach(transfer);
      _emit();
    } catch (error) {
      await repository
          .completeMovieDownload(
            requestId: authorization.requestId,
            ownerUserId: authorization.ownerUserId,
            completed: false,
            failureReason: 'The device could not start the background transfer.',
          )
          .catchError((_) {});
      rethrow;
    }
  }

  Future<void> pauseDownload(String taskId) async {
    final transfer = _transfers[taskId];
    if (transfer == null) return;
    await transfer.pause();
    _emit();
  }

  Future<void> resumeOrRetryDownload(String taskId) async {
    _ensureReady();

    final transfer = _transfers[taskId];
    if (transfer == null) {
      throw const DownloadServiceException(
        'This download is no longer available in the queue.',
      );
    }

    final status = transfer.statusNotifier.value;
    if (status == TaskStatus.complete) {
      await retryCompletion(taskId);
      return;
    }
    if (status == TaskStatus.paused) {
      await transfer.resume();
      _emit();
      return;
    }
    if (status != TaskStatus.failed && status != TaskStatus.notFound) {
      throw const DownloadServiceException(
        'This download cannot be retried in its current state.',
      );
    }

    if (status == TaskStatus.failed || status == TaskStatus.notFound) {
      await _finalizeFailure(
        transfer,
        reason: 'Download interrupted before completion; retry requested.',
      );
      if (!_failureReceipts.contains(taskId)) {
        throw DownloadServiceException(
          _errors[taskId] ?? 'PAXI could not confirm the interrupted download. Try again.',
        );
      }
    }

    final metadata = _metadataFor(transfer);
    final requestId = metadata['requestId'];
    final movieId = metadata['movieId'];
    final ownerUserId = metadata['ownerUserId'];
    final title = metadata['title'];
    final slug = metadata['slug'];

    if (requestId is! String ||
        movieId is! String ||
        ownerUserId is! String ||
        title is! String) {
      throw const DownloadServiceException(
        'PAXI could not recover the details for this download.',
      );
    }

    final authorization = await _authorizationForRetry(
      requestId: requestId,
      movieId: movieId,
      ownerUserId: ownerUserId,
      metadata: metadata,
    );

    final nextTransfer = await FileDownloader().transfers.start(
      _createTask(
        authorization: authorization,
        movieId: movieId,
        title: title,
        slug: slug is String ? slug : movieId,
      ),
    );
    _attach(nextTransfer);
    _emit();
  }

  Future<DownloadAuthorization> _authorizationForRetry({
    required String requestId,
    required String movieId,
    required String ownerUserId,
    required Map<String, dynamic> metadata,
  }) async {
    final repository = _requireRepository();

    if (_authorizationStillValid(metadata)) {
      try {
        return await repository.refreshMovieDownload(
          requestId: requestId,
          ownerUserId: ownerUserId,
        );
      } on DownloadServiceException catch (error) {
        if (error.code != 'DOWNLOAD_AUTH_EXPIRED') rethrow;
      }
    }

    try {
      return await repository.authorizeMovieDownload(movieId);
    } on DownloadServiceException catch (error) {
      // The database expiry and phone clock can differ slightly. Refresh the
      // original authorization once if the server still sees it as active.
      if (error.code == 'DOWNLOAD_IN_PROGRESS') {
        return repository.refreshMovieDownload(
          requestId: requestId,
          ownerUserId: ownerUserId,
        );
      }
      rethrow;
    }
  }

  bool _authorizationStillValid(Map<String, dynamic> metadata) {
    final expiryValue = metadata['expiresAt'];
    final expiry = DateTime.tryParse(
      expiryValue is String ? expiryValue : '',
    );
    return expiry != null &&
        DateTime.now().toUtc().isBefore(expiry.toUtc());
  }

  Future<void> cancelDownload(String taskId) async {
    final transfer = _transfers[taskId];
    if (transfer == null) return;

    await transfer.cancel();
    if (transfer.statusNotifier.value == TaskStatus.canceled) {
      await _finalizeFailure(
        transfer,
        reason: 'Download canceled by the user.',
      );
    }
    _emit();
  }

  Future<void> retryCompletion(String taskId) async {
    final transfer = _transfers[taskId];
    if (transfer == null) return;

    final status = transfer.statusNotifier.value;
    if (status == TaskStatus.complete) {
      await _finalizeCompletion(transfer);
    } else if (status == TaskStatus.canceled ||
        status == TaskStatus.failed ||
        status == TaskStatus.notFound) {
      await _finalizeFailure(
        transfer,
        reason: status == TaskStatus.canceled
            ? 'Download canceled by the user.'
            : 'Download interrupted before completion.',
      );
    }
  }

  /// Returns a verified, app-private movie file for offline playback.
  /// The file is only exposed to the account that created the download, and
  /// only after the server has acknowledged the completion receipt.
  Future<File> getCompletedFile(String taskId) async {
    _ensureReady();
    final transfer = _transfers[taskId];
    if (transfer == null || transfer.statusNotifier.value != TaskStatus.complete) {
      throw const DownloadServiceException(
        'This movie has not finished downloading yet.',
      );
    }

    final metadata = _metadataFor(transfer);
    final ownerUserId = metadata['ownerUserId'];
    if (ownerUserId is! String || ownerUserId != _requireRepository().currentUserId) {
      throw const DownloadServiceException(
        'Sign in to the PAXI account that downloaded this movie.',
      );
    }

    if (!_completedReceipts.contains(taskId)) {
      await _finalizeCompletion(transfer);
    }
    if (!_completedReceipts.contains(taskId)) {
      throw DownloadServiceException(
        _errors[taskId] ?? 'PAXI could not confirm this saved download yet.',
      );
    }

    final file = await transfer.file;
    if (!await file.exists()) {
      throw const DownloadServiceException(
        'The saved movie file is missing from this device. Download it again.',
      );
    }
    final actualLength = await file.length();
    final expectedLength = _asInt(metadata['contentLength']);
    if (actualLength <= 0 ||
        (expectedLength != null && expectedLength > 0 && actualLength != expectedLength)) {
      throw const DownloadServiceException(
        'The saved movie file failed its integrity check. Download it again.',
      );
    }
    return file;
  }

  void _attach(Transfer transfer) {
    final taskId = transfer.task.taskId;
    _transfers[taskId] = transfer;
    if (!_attached.add(taskId)) return;

    transfer.statusNotifier.addListener(() {
      _processCurrentStatus(transfer);
      _emit();
    });
    transfer.progressNotifier.addListener(_emit);
  }

  void _processCurrentStatus(Transfer transfer) {
    if (!_isLatestTaskForRequest(transfer)) return;

    final status = transfer.statusNotifier.value;
    if (status == TaskStatus.complete) {
      unawaited(_finalizeCompletion(transfer));
    } else if (status == TaskStatus.canceled) {
      unawaited(
        _finalizeFailure(
          transfer,
          reason: 'Download canceled by the device or user.',
        ),
      );
    }
  }

  bool _isLatestTaskForRequest(Transfer transfer) {
    final metadata = _metadataFor(transfer);
    final requestId = metadata['requestId'];
    final movieId = metadata['movieId'];
    if (requestId is! String) return true;

    for (final other in _transfers.values) {
      if (other.task.taskId == transfer.task.taskId) continue;
      final otherMetadata = _metadataFor(other);
      if (otherMetadata['requestId'] == requestId &&
          other.task.taskId.compareTo(transfer.task.taskId) > 0) {
        return false;
      }
      // A retry after the authorization expired may receive a new request ID.
      // Only the newest local transfer for this movie should be shown.
      if (movieId is String &&
          otherMetadata['movieId'] == movieId &&
          other.task.taskId.compareTo(transfer.task.taskId) > 0) {
        return false;
      }
    }
    return true;
  }

  Future<void> _finalizeCompletion(Transfer transfer) async {
    final taskId = transfer.task.taskId;
    final lock = '$taskId:complete';
    if (_completedReceipts.contains(taskId) || !_finalizing.add(lock)) return;

    try {
      final metadata = _metadataFor(transfer);
      final requestId = metadata['requestId'];
      final ownerUserId = metadata['ownerUserId'];
      final expectedLength = _asInt(metadata['contentLength']);

      if (requestId is! String || ownerUserId is! String) {
        throw const DownloadServiceException(
          'This download is missing its PAXI authorization reference.',
        );
      }

      final file = await transfer.file;
      if (!await file.exists()) {
        throw const DownloadServiceException(
          'PAXI could not find the downloaded movie file on this device.',
        );
      }

      final actualLength = await file.length();
      if (actualLength <= 0 ||
          (expectedLength != null &&
              expectedLength > 0 &&
              actualLength != expectedLength)) {
        throw const DownloadServiceException(
          'The downloaded file could not be verified. Retry the download.',
        );
      }

      await _requireRepository().completeMovieDownload(
        requestId: requestId,
        ownerUserId: ownerUserId,
        completed: true,
        bytesReceived: actualLength,
      );
      _completedReceipts.add(taskId);
      _errors.remove(taskId);
    } catch (error) {
      _errors[taskId] = error.toString();
    } finally {
      _finalizing.remove(lock);
      _emit();
    }
  }

  Future<void> _finalizeFailure(
    Transfer transfer, {
    required String reason,
  }) async {
    final taskId = transfer.task.taskId;
    final lock = '$taskId:failed';
    if (_failureReceipts.contains(taskId) || !_finalizing.add(lock)) return;

    if (!_isLatestTaskForRequest(transfer)) {
      _finalizing.remove(lock);
      return;
    }

    try {
      final metadata = _metadataFor(transfer);
      final requestId = metadata['requestId'];
      final ownerUserId = metadata['ownerUserId'];

      if (requestId is! String || ownerUserId is! String) {
        throw const DownloadServiceException(
          'This canceled download is missing its PAXI authorization reference.',
        );
      }

      await _requireRepository().completeMovieDownload(
        requestId: requestId,
        ownerUserId: ownerUserId,
        completed: false,
        failureReason: reason,
      );
      _failureReceipts.add(taskId);
      _errors.remove(taskId);
    } on DownloadServiceException catch (error) {
      // The backend refuses failure receipts for already-expired requests.
      // There is no active authorization left to release in that case.
      if (error.code == 'REQUEST_EXPIRED') {
        _failureReceipts.add(taskId);
        _errors.remove(taskId);
      } else {
        _errors[taskId] = error.message;
      }
    } catch (error) {
      _errors[taskId] = error.toString();
    } finally {
      _finalizing.remove(lock);
      _emit();
    }
  }

  List<PaxiDownloadEntry> _snapshot({required String? ownerUserId}) {
    if (ownerUserId == null) return const <PaxiDownloadEntry>[];

    final entries = <PaxiDownloadEntry>[];
    for (final transfer in _transfers.values) {
      final metadata = _metadataFor(transfer);
      final requestId = metadata['requestId'];
      final movieId = metadata['movieId'];
      final title = metadata['title'];
      final taskOwner = metadata['ownerUserId'];

      if (requestId is! String ||
          movieId is! String ||
          title is! String ||
          taskOwner != ownerUserId ||
          !_isLatestTaskForRequest(transfer)) {
        continue;
      }

      final taskId = transfer.task.taskId;
      final status = transfer.statusNotifier.value;
      entries.add(
        PaxiDownloadEntry(
          taskId: taskId,
          movieId: movieId,
          title: title,
          requestId: requestId,
          ownerUserId: taskOwner as String,
          status: status,
          progress: transfer.progressNotifier.value,
          filename: metadata['filename'] is String
              ? metadata['filename'] as String
              : title,
          contentLength: _asInt(metadata['contentLength']),
          error: _errors[taskId],
          completionPending:
              status == TaskStatus.complete &&
              !_completedReceipts.contains(taskId),
          failurePending:
              (status == TaskStatus.canceled ||
                  status == TaskStatus.failed ||
                  status == TaskStatus.notFound) &&
              !_failureReceipts.contains(taskId),
        ),
      );
    }

    entries.sort((a, b) => b.taskId.compareTo(a.taskId));
    return entries;
  }

  Map<String, dynamic> _metadataFor(Transfer transfer) {
    try {
      final decoded = jsonDecode(transfer.task.metaData);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return const <String, dynamic>{};
  }

  DownloadTask _createTask({
    required DownloadAuthorization authorization,
    required String movieId,
    required String title,
    required String slug,
  }) {
    final safeMovieId = _safeSegment(movieId);
    final safeSlug = _safeSegment(slug);
    final timestamp = DateTime.now().microsecondsSinceEpoch;
    final extension = _safeExtension(authorization.filename);
    final filename = '$safeSlug-$timestamp$extension';

    return DownloadTask(
      taskId: 'paxi-$safeMovieId-$timestamp',
      url: authorization.url,
      filename: filename,
      displayName: title,
      directory: 'paxi-downloads',
      baseDirectory: BaseDirectory.applicationDocuments,
      group: _group,
      updates: Updates.statusAndProgress,
      retries: 2,
      allowPause: true,
      transferHints: const <TransferHint>{
        TransferHint.userInitiated,
        TransferHint.largeFile,
      },
      stallTimeout: const Duration(minutes: 3),
      metaData: jsonEncode({
        'requestId': authorization.requestId,
        'ownerUserId': authorization.ownerUserId,
        'movieId': movieId,
        'title': title,
        'slug': slug,
        'filename': filename,
        'contentLength': authorization.contentLength,
        'expiresAt': authorization.expiresAt?.toUtc().toIso8601String(),
        'source': authorization.source,
        'passExpiresAt': authorization.passExpiresAt,
      }),
    );
  }

  DownloadRepository _requireRepository() {
    final repository = _repository;
    if (repository == null) {
      throw const DownloadServiceException(
        'PAXI download services are not connected on this build.',
      );
    }
    return repository;
  }

  void _ensureReady() {
    if (!_initialized) {
      throw DownloadServiceException(
        _initializationError ??
            'The PAXI background download service is not ready.',
      );
    }
    if (_requireRepository().currentUserId == null) {
      throw const DownloadServiceException(
        'Sign in to your PAXI account before downloading.',
      );
    }
  }

  void _emit() {
    if (!_updates.isClosed) _updates.add(null);
  }

  static int? _asInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.round();
    if (value is String) return int.tryParse(value);
    return null;
  }

  static String _safeSegment(String value) {
    final clean = value
        .replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_')
        .replaceAll(RegExp(r'_+'), '_');
    return clean.isEmpty ? 'paxi-movie' : clean;
  }

  static String _safeExtension(String filename) {
    final leaf = filename.split(RegExp(r'[/\\]')).last;
    final dot = leaf.lastIndexOf('.');
    if (dot < 0 || dot == leaf.length - 1) return '.mp4';

    final extension = leaf.substring(dot).toLowerCase();
    const allowed = <String>{
      '.mp4',
      '.m4v',
      '.mkv',
      '.mov',
      '.webm',
      '.avi',
    };
    return allowed.contains(extension) ? extension : '.mp4';
  }
}
