import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:movieplayer/features/local_videos/data/local_video_library_repository.dart';

void main() {
  late Directory directory;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('paxi_local_videos_');
  });

  tearDown(() async {
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  });

  test('lists only supported video files newest first', () async {
    final older = File(
      '${directory.path}${Platform.pathSeparator}older.mp4',
    );
    final newer = File(
      '${directory.path}${Platform.pathSeparator}newer.mkv',
    );
    final ignored = File(
      '${directory.path}${Platform.pathSeparator}notes.txt',
    );

    await older.writeAsBytes(<int>[1, 2, 3]);
    await newer.writeAsBytes(<int>[1, 2, 3, 4, 5]);
    await ignored.writeAsString('not a video');
    await older.setLastModified(DateTime(2024, 1, 1));
    await newer.setLastModified(DateTime(2025, 1, 1));

    final videos = await LocalVideoLibraryRepository(
      directory: directory,
    ).loadVideos();

    expect(videos, hasLength(2));
    expect(videos.first.title, 'newer.mkv');
    expect(videos.last.title, 'older.mp4');
    expect(videos.first.sizeBytes, 5);
  });

  test('recognises supported formats only', () {
    expect(LocalVideoLibraryRepository.supportsExtension('film.mp4'), isTrue);
    expect(LocalVideoLibraryRepository.supportsExtension('film.MOV'), isTrue);
    expect(LocalVideoLibraryRepository.supportsExtension('notes.txt'), isFalse);
    expect(LocalVideoLibraryRepository.supportsExtension('unknown'), isFalse);
  });

  test('removing an imported video only targets the private library', () async {
    final localFile = File(
      '${directory.path}${Platform.pathSeparator}local.mp4',
    );
    await localFile.writeAsBytes(<int>[8, 9, 10]);
    final video = PaxiLocalVideo(
      file: localFile,
      sizeBytes: 3,
      modifiedAt: DateTime(2025),
    );
    final repository = LocalVideoLibraryRepository(directory: directory);

    await repository.removeFromPaxi(video);

    expect(await localFile.exists(), isFalse);
  });

  test('refuses to delete a file outside the library directory', () async {
    final outside = await Directory.systemTemp.createTemp('paxi_outside_');
    addTearDown(() async {
      if (await outside.exists()) {
        await outside.delete(recursive: true);
      }
    });
    final outsideFile = File(
      '${outside.path}${Platform.pathSeparator}do-not-delete.mp4',
    );
    await outsideFile.writeAsBytes(<int>[1, 2, 3]);

    final video = PaxiLocalVideo(
      file: outsideFile,
      sizeBytes: 3,
      modifiedAt: DateTime(2025),
    );

    await expectLater(
      LocalVideoLibraryRepository(
        directory: directory,
      ).removeFromPaxi(video),
      throwsA(isA<FileSystemException>()),
    );
    expect(await outsideFile.exists(), isTrue);
  });
}
