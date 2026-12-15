import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';

class PaxiLocalVideo {
  const PaxiLocalVideo({
    required this.file,
    required this.sizeBytes,
    required this.modifiedAt,
  });

  final File file;
  final int sizeBytes;
  final DateTime modifiedAt;

  String get title {
    final segments = file.uri.pathSegments;
    return segments.isEmpty ? 'Local video' : Uri.decodeComponent(segments.last);
  }

  String get path => file.path;
}

class LocalVideoImportResult {
  const LocalVideoImportResult({
    required this.imported,
    required this.skippedNames,
  });

  final List<PaxiLocalVideo> imported;
  final List<String> skippedNames;
}

typedef LocalVideoImportProgress = void Function(
  String fileName,
  int current,
  int total,
);

/// Stores only videos deliberately selected by the user in PAXI's private
/// app directory. The app never scans shared storage or requests all-files
/// access. Original device files are never changed or removed.
class LocalVideoLibraryRepository {
  LocalVideoLibraryRepository({Directory? directory})
      : _providedDirectory = directory;

  static const Set<String> supportedExtensions = <String>{
    'mp4',
    'm4v',
    'mov',
    'mkv',
    'webm',
    '3gp',
    'ts',
  };

  final Directory? _providedDirectory;

  static bool supportsExtension(String nameOrExtension) {
    final value = nameOrExtension.trim().toLowerCase();
    final dot = value.lastIndexOf('.');
    final extension = dot >= 0 ? value.substring(dot + 1) : value;
    return supportedExtensions.contains(extension);
  }

  Future<Directory> _libraryDirectory() async {
    final provided = _providedDirectory;
    final directory = provided ??
        Directory(
          (await getApplicationSupportDirectory()).path +
              Platform.pathSeparator +
              'PaxiMovie' +
              Platform.pathSeparator +
              'LocalVideos',
        );
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    return directory;
  }

  Future<List<PaxiLocalVideo>> loadVideos() async {
    final directory = await _libraryDirectory();
    final entities = await directory.list(followLinks: false).toList();
    final videos = <PaxiLocalVideo>[];

    for (final entity in entities) {
      if (entity is! File || !supportsExtension(entity.path)) continue;
      try {
        final stat = await entity.stat();
        if (stat.type != FileSystemEntityType.file || stat.size <= 0) continue;
        videos.add(
          PaxiLocalVideo(
            file: entity,
            sizeBytes: stat.size,
            modifiedAt: stat.modified,
          ),
        );
      } on FileSystemException {
        // A file may have been removed while the library is being refreshed.
      }
    }

    videos.sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
    return List<PaxiLocalVideo>.unmodifiable(videos);
  }

  Future<LocalVideoImportResult> importFromDevice({
    LocalVideoImportProgress? onProgress,
  }) async {
    // The operating system picker grants access only to the files the user
    // selects. Multiple selection lets PAXI create a genuine local playlist.
    final selected = await FilePicker.pickFiles(type: FileType.video);
    if (selected.isEmpty) {
      return const LocalVideoImportResult(
        imported: <PaxiLocalVideo>[],
        skippedNames: <String>[],
      );
    }

    final directory = await _libraryDirectory();
    final imported = <PaxiLocalVideo>[];
    final skipped = <String>[];

    for (var index = 0; index < selected.length; index++) {
      final source = selected[index];
      onProgress?.call(source.name, index + 1, selected.length);

      if (!supportsExtension(source.name)) {
        skipped.add(source.name);
        continue;
      }

      final safeName = source.name.replaceAll(
        RegExp(r'[^A-Za-z0-9._-]'),
        '_',
      );
      final uniqueName =
          DateTime.now().microsecondsSinceEpoch.toString() +
              '_' +
              safeName;
      final destination = File(
        directory.path + Platform.pathSeparator + uniqueName,
      );
      IOSink? sink;

      try {
        // Stream the source into app-private storage so large movies are
        // never loaded entirely into memory.
        sink = destination.openWrite(mode: FileMode.writeOnly);
        await for (final chunk in source.readAsByteStream()) {
          sink.add(chunk);
        }
        await sink.flush();
        await sink.close();
        sink = null;

        final stat = await destination.stat();
        if (stat.size <= 0) {
          throw const FileSystemException(
            'The selected video could not be copied completely.',
          );
        }

        imported.add(
          PaxiLocalVideo(
            file: destination,
            sizeBytes: stat.size,
            modifiedAt: stat.modified,
          ),
        );
      } catch (_) {
        if (sink != null) {
          try {
            await sink.close();
          } catch (_) {}
        }
        try {
          if (await destination.exists()) {
            await destination.delete();
          }
        } catch (_) {}
        skipped.add(source.name);
      }
    }

    return LocalVideoImportResult(
      imported: List<PaxiLocalVideo>.unmodifiable(imported),
      skippedNames: List<String>.unmodifiable(skipped),
    );
  }

  Future<void> removeFromPaxi(PaxiLocalVideo video) async {
    final directory = await _libraryDirectory();
    final expectedParent = directory.absolute.path;
    final actualParent = video.file.parent.absolute.path;
    if (actualParent != expectedParent ||
        !supportsExtension(video.file.path)) {
      throw const FileSystemException(
        'PAXI can only remove videos imported into its local library.',
      );
    }
    if (await video.file.exists()) {
      await video.file.delete();
    }
  }
}
