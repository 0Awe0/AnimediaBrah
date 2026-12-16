import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:animediabrah/core/database/app_database.dart';
import 'package:animediabrah/data/downloads/file_offline_content_store.dart';
import 'package:animediabrah/data/repositories/drift_download_repository.dart';
import 'package:animediabrah/domain/entities/chapter.dart';
import 'package:animediabrah/domain/entities/chapter_content.dart';
import 'package:animediabrah/domain/entities/content_type.dart';
import 'package:animediabrah/domain/entities/download_task.dart';
import 'package:animediabrah/domain/entities/offline_chapter.dart';
import 'package:animediabrah/domain/entities/offline_chapter_content.dart';
import 'package:animediabrah/domain/services/chapter_content_service.dart';
import 'package:animediabrah/domain/services/chapter_media_resolver.dart';
import 'package:animediabrah_extractors/animediabrah_extractors.dart';

void main() {
  late AppDatabase db;
  late DriftDownloadRepository downloads;
  late Directory root;
  late LibraryEntryRow entry;
  late ChapterRow chapter;
  late int downloadId;
  late FileOfflineContentStore store;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    downloads = DriftDownloadRepository(db);
    root = await Directory.systemTemp.createTemp('animediabrah_offline_');

    final libraryId = await db.insertEntry(
      LibraryEntriesCompanion.insert(
        title: 'The Lantern Library',
        type: ContentType.manga,
        sourceUrl: 'https://example.com/lantern',
      ),
    );
    final chapterId = await db
        .into(db.chapters)
        .insert(
          ChaptersCompanion.insert(
            libraryId: libraryId,
            title: 'Chapter 1',
            position: 0,
            url: const Value('https://example.com/lantern/1'),
          ),
        );
    entry = (await db.entryById(libraryId))!;
    chapter = (await db.chapterById(chapterId))!;
    downloadId = await db.insertDownload(
      DownloadsCompanion.insert(
        libraryId: libraryId,
        chapterId: chapterId,
        entryTitle: entry.title,
        chapterTitle: chapter.title,
        type: ContentType.manga,
        status: DownloadStatus.completed,
        directory: Value(root.path),
      ),
    );
    store = FileOfflineContentStore(downloads);
  });

  tearDown(() async {
    await db.close();
    if (await root.exists()) {
      await root.delete(recursive: true);
    }
  });

  Future<void> writeManifest(OfflineChapterManifest manifest) async {
    await File(p.join(root.path, 'manifest.json'))
        .writeAsString(jsonEncode(manifest.toJson()));
  }

  Future<void> writeFile(String name, [String contents = 'data']) {
    return File(p.join(root.path, name)).writeAsString(contents);
  }

  test('loads verified manga pages', () async {
    await writeFile('page_0001.jpg');
    await writeFile('page_0002.png');
    await writeManifest(
      const OfflineChapterManifest(
        type: ContentType.manga,
        title: 'Chapter 1',
        pages: ['page_0001.jpg', 'page_0002.png'],
      ),
    );

    final saved = await store.forChapter(chapter.id);
    expect(saved, isNotNull);
    expect(saved!.pageUris, hasLength(2));
    expect(saved.pageUris.first.scheme, 'file');
    expect(
      saved.pageUris.first.toFilePath(),
      p.join(root.path, 'page_0001.jpg'),
    );
  });

  test('rejects a manga download with a missing page', () async {
    await writeFile('page_0001.jpg');
    await writeManifest(
      const OfflineChapterManifest(
        type: ContentType.manga,
        title: 'Chapter 1',
        pages: ['page_0001.jpg', 'page_0002.jpg'],
      ),
    );

    expect(await store.forChapter(chapter.id), isNull);
  });

  test('requires a plain relative filename for an offline chapter', () async {
    await writeFile('chapter.txt', 'The lanterns woke one by one.');
    await writeManifest(
      OfflineChapterManifest(
        type: ContentType.novel,
        title: 'Chapter 1',
        textFile: p.join(root.path, 'chapter.txt'),
      ),
    );

    expect(await store.forChapter(chapter.id), isNull);
  });

  test('loads novel text and anime sources', () async {
    await writeFile('chapter.txt', 'The lanterns woke one by one.');
    await writeManifest(
      const OfflineChapterManifest(
        type: ContentType.novel,
        title: 'Chapter 1',
        textFile: 'chapter.txt',
      ),
    );

    var saved = await store.forChapter(chapter.id);
    expect(saved!.text, 'The lanterns woke one by one.');

    await writeFile('video.m3u8', '#EXTM3U');
    await writeFile('subtitle_001.vtt', 'WEBVTT');
    await writeManifest(
      const OfflineChapterManifest(
        type: ContentType.anime,
        title: 'Episode 1',
        playlistFile: 'video.m3u8',
        subtitleFiles: ['subtitle_001.vtt', 'missing.vtt'],
      ),
    );

    saved = await store.forChapter(chapter.id);
    expect(saved, isNotNull);
    expect(saved!.videoUri!.toFilePath(), p.join(root.path, 'video.m3u8'));
    expect(saved.videoMimeType, 'application/x-mpegURL');
    expect(saved.manifest.subtitleFiles, ['subtitle_001.vtt']);
    expect(
      saved.subtitleUris.single.toFilePath(),
      p.join(root.path, 'subtitle_001.vtt'),
    );
  });

  test('ignores downloads that are not complete', () async {
    await db.updateDownload(
      downloadId,
      const DownloadsCompanion(status: Value(DownloadStatus.paused)),
    );
    await expectLater(store.forChapter(chapter.id), completion(isNull));
  });

  test('returns null for a corrupt manifest', () async {
    await writeFile('manifest.json', 'not json');
    expect(await store.forChapter(chapter.id), isNull);
  });

  group('ChapterMediaResolver', () {
    final online = _FakeOnlineService();
    final startedChapter = _chapter(downloaded: true);
    final networkChapter = _chapter(downloaded: false);

    test('prefers saved manga pages', () async {
      final resolver = ChapterMediaResolver(
        online: online,
        offline: (id) async => OfflineChapterContent(
          directory: p.join(Directory.systemTemp.path, 'downloads'),
          manifest: const OfflineChapterManifest(
            type: ContentType.manga,
            title: 'Saved chapter',
            pages: ['page_0001.jpg'],
          ),
        ),
      );

      final content = await resolver.loadManga(startedChapter);
      expect(content.pages.single.scheme, 'file');
      expect(content.title, 'Saved chapter');
    });

    test('falls back to the network when no copy is saved', () async {
      final resolver = ChapterMediaResolver(
        online: online,
        offline: (id) async => null,
      );

      final content = await resolver.loadManga(startedChapter);
      expect(content.pages.single.toString(), 'https://online.example/1.jpg');
    });

    test('only consults the offline store for downloaded chapters', () async {
      var lookups = 0;
      final resolver = ChapterMediaResolver(
        online: online,
        offline: (id) async {
          lookups++;
          return null;
        },
      );

      await resolver.loadNovel(networkChapter);
      expect(lookups, 0);

      await resolver.loadNovel(startedChapter);
      expect(lookups, 1);
    });

    test('builds an offline video with its subtitles', () async {
      final resolver = ChapterMediaResolver(
        online: online,
        offline: (id) async => OfflineChapterContent(
          directory: p.join(Directory.systemTemp.path, 'downloads'),
          manifest: const OfflineChapterManifest(
            type: ContentType.anime,
            title: 'Saved episode',
            playlistFile: 'video.m3u8',
            subtitleFiles: ['subtitle_001.vtt'],
          ),
        ),
      );

      final content = await resolver.loadVideo(startedChapter);
      expect(content.url.scheme, 'file');
      expect(content.mimeType, 'application/x-mpegURL');
      expect(content.subtitleUrls, hasLength(1));
    });
  });
}

Chapter _chapter({required bool downloaded}) {
  return Chapter(
    id: 1,
    libraryId: 1,
    title: 'Chapter 1',
    position: 0,
    isDownloaded: downloaded,
  );
}

class _FakeOnlineService extends ChapterContentService {
  _FakeOnlineService() : super(registry: ExtractorRegistry());

  @override
  Future<MangaContent> loadManga(Chapter chapter) async {
    return MangaContent(pages: [Uri.parse('https://online.example/1.jpg')]);
  }

  @override
  Future<NovelContent> loadNovel(Chapter chapter) async {
    return const NovelContent(text: 'online text');
  }

  @override
  Future<VideoContent> loadVideo(Chapter chapter) async {
    return VideoContent(url: Uri.parse('https://online.example/video.m3u8'));
  }
}
