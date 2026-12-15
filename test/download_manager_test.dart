import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:animediabrah/core/database/app_database.dart';
import 'package:animediabrah/data/repositories/drift_download_repository.dart';
import 'package:animediabrah/data/repositories/drift_library_repository.dart';
import 'package:animediabrah/domain/entities/chapter.dart';
import 'package:animediabrah/domain/entities/chapter_content.dart';
import 'package:animediabrah/domain/entities/content_type.dart';
import 'package:animediabrah/domain/entities/download_preferences.dart';
import 'package:animediabrah/domain/entities/download_task.dart';
import 'package:animediabrah/domain/entities/library_entry.dart';
import 'package:animediabrah/domain/entities/offline_chapter.dart';
import 'package:animediabrah/domain/services/download_client.dart';
import 'package:animediabrah/domain/services/download_manager.dart';
import 'package:animediabrah/domain/services/download_preferences_store.dart';
import 'package:animediabrah/domain/services/download_scheduler.dart';
import 'package:animediabrah/domain/services/download_storage.dart';
import 'package:animediabrah/domain/services/network_status_service.dart';
import 'package:animediabrah/domain/services/offline_content_loader.dart';

void main() {
  late AppDatabase db;
  late DriftLibraryRepository library;
  late DriftDownloadRepository downloads;
  late _FakeContent content;
  late _FakeClient client;
  late _FakeStorage storage;
  late _FakePreferences preferences;
  late _FakeNetwork network;
  late _RecordingScheduler scheduler;
  late DownloadManager manager;
  late LibraryEntry entry;
  late Chapter chapter;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    library = DriftLibraryRepository(db);
    downloads = DriftDownloadRepository(db);
    content = _FakeContent();
    client = _FakeClient();
    storage = _FakeStorage();
    preferences = _FakePreferences(const DownloadPreferences());
    network = _FakeNetwork(unmetered: true);
    scheduler = _RecordingScheduler();
    manager = DownloadManager(
      repository: downloads,
      library: library,
      content: content,
      client: client,
      storage: storage,
      preferences: preferences,
      network: network,
      scheduler: scheduler,
    );

    final entryId = await library.saveEntry(
      const LibraryEntry(
        title: 'The Lantern Library',
        type: ContentType.manga,
        sourceUrl: 'https://example.com/lantern',
      ),
    );
    await library.replaceChapters(entryId, [
      const ChapterDraft(
        title: 'Chapter 1',
        number: '1',
        url: 'https://example.com/lantern/1',
      ),
    ]);
    entry = (await library.findEntry(entryId))!;
    chapter = (await library.chaptersFor(entryId)).single;
  });

  tearDown(() async {
    manager.dispose();
    await db.close();
  });

  test('saves manga pages and marks the chapter downloaded', () async {
    content.manga = MangaContent(
      pages: [
        Uri.parse('https://cdn.example.com/1.jpg'),
        Uri.parse('https://cdn.example.com/2.webp'),
      ],
      title: 'Chapter 1',
    );

    final task = await manager.enqueue(entry: entry, chapter: chapter);
    expect(task.status, DownloadStatus.queued);

    await manager.processQueue();

    final saved = await downloads.findForChapter(chapter.id!);
    expect(saved, isNotNull);
    expect(saved!.status, DownloadStatus.completed);
    expect(saved.progress, 1);
    expect(saved.bytesDownloaded, greaterThan(0));
    expect(storage.created, contains(saved.directory));

    final manifest = storage.manifests.single;
    expect(manifest.type, ContentType.manga);
    expect(manifest.pages, ['page_0001.jpg', 'page_0002.webp']);

    expect(client.downloads.map((uri) => uri.toString()), [
      'https://cdn.example.com/1.jpg',
      'https://cdn.example.com/2.webp',
    ]);

    final updatedChapter = await library.findChapter(chapter.id!);
    expect(updatedChapter!.isDownloaded, isTrue);
    expect(scheduler.runs, greaterThan(0));
  });

  test('saves novel text as a chapter file', () async {
    await _convertToNovel(library, entry);
    entry = (await library.findEntry(entry.id!))!;
    chapter = (await library.chaptersFor(entry.id!)).single;
    content.novel = NovelContent(
      text: 'The lanterns woke one by one.',
      title: 'Chapter 1',
    );

    await manager.enqueue(entry: entry, chapter: chapter);
    await manager.processQueue();

    final saved = await downloads.findForChapter(chapter.id!);
    expect(saved!.status, DownloadStatus.completed);

    final manifest = storage.manifests.single;
    expect(manifest.type, ContentType.novel);
    expect(manifest.textFile, 'chapter.txt');
    expect(
      storage.texts[saved.directory! + r'\chapter.txt'] ??
          storage.texts['${saved.directory}/chapter.txt'],
      'The lanterns woke one by one.',
    );
  });

  test('saves the best HLS variant as a local playlist', () async {
    await _convertToAnime(library, entry);
    entry = (await library.findEntry(entry.id!))!;
    chapter = (await library.chaptersFor(entry.id!)).single;
    content.video = VideoContent(
      url: Uri.parse('https://cdn.example.com/master.m3u8'),
      mimeType: 'application/x-mpegURL',
      subtitleUrls: [Uri.parse('https://cdn.example.com/en.vtt')],
    );
    client.textResponses['https://cdn.example.com/master.m3u8'] = '''
#EXTM3U
#EXT-X-STREAM-INF:BANDWIDTH=800000
720/index.m3u8
#EXT-X-STREAM-INF:BANDWIDTH=3000000
1080/index.m3u8
''';
    client.textResponses['https://cdn.example.com/1080/index.m3u8'] = '''
#EXTM3U
#EXT-X-TARGETDURATION:8
#EXT-X-MAP:URI="init.mp4"
#EXTINF:7.5,
seg_1.ts
#EXTINF:8.0,
seg_2.ts
#EXT-X-ENDLIST
''';

    await manager.enqueue(entry: entry, chapter: chapter);
    await manager.processQueue();

    final saved = await downloads.findForChapter(chapter.id!);
    expect(saved!.status, DownloadStatus.completed);

    expect(client.textFetches.map((uri) => uri.toString()), [
      'https://cdn.example.com/master.m3u8',
      'https://cdn.example.com/1080/index.m3u8',
    ]);
    expect(
      client.downloads.map((uri) => uri.toString()),
      containsAll([
        'https://cdn.example.com/1080/init.mp4',
        'https://cdn.example.com/1080/seg_1.ts',
        'https://cdn.example.com/1080/seg_2.ts',
        'https://cdn.example.com/en.vtt',
      ]),
    );

    final manifest = storage.manifests.single;
    expect(manifest.type, ContentType.anime);
    expect(manifest.playlistFile, 'video.m3u8');
    expect(manifest.videoFile, isNull);
    expect(manifest.subtitleFiles, ['subtitle_001.vtt']);

    final playlist = storage.texts.entries
        .firstWhere((entry) => entry.key.endsWith('video.m3u8'))
        .value;
    expect(playlist, contains('#EXT-X-MAP:URI="init_000.mp4"'));
    expect(playlist, contains('segment_00000.ts'));
    expect(playlist, contains('segment_00001.ts'));
  });

  test('refuses encrypted HLS streams instead of bypassing DRM', () async {
    await _convertToAnime(library, entry);
    entry = (await library.findEntry(entry.id!))!;
    chapter = (await library.chaptersFor(entry.id!)).single;
    content.video = VideoContent(
      url: Uri.parse('https://cdn.example.com/index.m3u8'),
      mimeType: 'application/x-mpegURL',
    );
    client.textResponses['https://cdn.example.com/index.m3u8'] = '''
#EXTM3U
#EXT-X-KEY:METHOD=AES-128,URI="key.bin"
#EXTINF:8.0,
seg_1.ts
''';

    await manager.enqueue(entry: entry, chapter: chapter);
    await manager.processQueue();

    final saved = await downloads.findForChapter(chapter.id!);
    expect(saved!.status, DownloadStatus.failed);
    expect(saved.error, contains('encrypted'));
    expect(client.downloads, isEmpty);
    expect(storage.manifests, isEmpty);
  });

  test('waits for an unmetered network when Wi-Fi only is on', () async {
    network.unmetered = false;
    content.manga = MangaContent(
      pages: [Uri.parse('https://cdn.example.com/1.jpg')],
    );

    final task = await manager.enqueue(entry: entry, chapter: chapter);
    await manager.processQueue();

    var saved = await downloads.findDownload(task.id!);
    expect(saved!.status, DownloadStatus.queued);
    expect(client.downloads, isEmpty);

    network.unmetered = true;
    await manager.processQueue();

    saved = await downloads.findDownload(task.id!);
    expect(saved!.status, DownloadStatus.completed);
    expect(client.downloads, hasLength(1));
  });

  test('pauses, resumes, and removes a download', () async {
    network.unmetered = false;
    content.manga = MangaContent(
      pages: [Uri.parse('https://cdn.example.com/1.jpg')],
    );

    final task = await manager.enqueue(entry: entry, chapter: chapter);

    await manager.pause(task.id!);
    var saved = await downloads.findDownload(task.id!);
    expect(saved!.status, DownloadStatus.paused);

    await manager.resume(task.id!);
    saved = await downloads.findDownload(task.id!);
    expect(saved!.status, DownloadStatus.queued);

    network.unmetered = true;
    await manager.processQueue();

    saved = await downloads.findDownload(task.id!);
    expect(saved!.status, DownloadStatus.completed);
    final directory = saved.directory!;

    await manager.remove(task.id!);
    expect(await downloads.findDownload(task.id!), isNull);
    expect(storage.deleted, contains(directory));

    final updatedChapter = await library.findChapter(chapter.id!);
    expect(updatedChapter!.isDownloaded, isFalse);
  });

  test('pauses every queued download and resumes them together', () async {
    await library.replaceChapters(entry.id!, const [
      ChapterDraft(
        title: 'Chapter 1',
        number: '1',
        url: 'https://example.com/lantern/1',
      ),
      ChapterDraft(
        title: 'Chapter 2',
        number: '2',
        url: 'https://example.com/lantern/2',
      ),
    ]);
    final chapters = await library.chaptersFor(entry.id!);
    network.unmetered = false;
    content.manga = MangaContent(
      pages: [Uri.parse('https://cdn.example.com/1.jpg')],
    );

    await manager.enqueue(entry: entry, chapter: chapters[0]);
    await manager.enqueue(entry: entry, chapter: chapters[1]);
    await manager.processQueue();
    expect(
      (await downloads.downloadsOnce()).map((task) => task.status),
      everyElement(DownloadStatus.queued),
    );

    expect(await manager.pauseAll(), 2);
    expect(
      (await downloads.downloadsOnce()).map((task) => task.status),
      everyElement(DownloadStatus.paused),
    );
    await manager.processQueue();
    expect(client.downloads, isEmpty);

    expect(await manager.resumePaused(), 2);
    network.unmetered = true;
    await manager.processQueue();
    expect(
      (await downloads.downloadsOnce()).map((task) => task.status),
      everyElement(DownloadStatus.completed),
    );
  });

  test('re-enqueueing a saved chapter reuses the completed row', () async {
    content.manga = MangaContent(
      pages: [Uri.parse('https://cdn.example.com/1.jpg')],
    );

    final first = await manager.enqueue(entry: entry, chapter: chapter);
    await manager.processQueue();
    final second = await manager.enqueue(entry: entry, chapter: chapter);

    expect(second.id, first.id);
    expect(second.status, DownloadStatus.completed);
    expect(await downloads.downloadsOnce(), hasLength(1));
  });

  test('requires a saved chapter before queueing', () async {
    await expectLater(
      manager.enqueue(
        entry: entry,
        chapter: const Chapter(libraryId: 1, title: 'Unsaved', position: 0),
      ),
      throwsA(isA<DownloadException>()),
    );
  });
}

Future<void> _convertToNovel(
  DriftLibraryRepository library,
  LibraryEntry entry,
) async {
  await library.saveEntry(entry.copyWith(type: ContentType.novel));
}

Future<void> _convertToAnime(
  DriftLibraryRepository library,
  LibraryEntry entry,
) async {
  await library.saveEntry(entry.copyWith(type: ContentType.anime));
}

class _FakeContent implements OfflineContentLoader {
  MangaContent manga = const MangaContent(pages: []);
  NovelContent novel = const NovelContent(text: '');
  VideoContent? video;

  @override
  Future<MangaContent> loadManga(Chapter chapter) async => manga;

  @override
  Future<NovelContent> loadNovel(Chapter chapter) async => novel;

  @override
  Future<VideoContent> loadVideo(Chapter chapter) async {
    final value = video;
    if (value == null) {
      throw const ChapterContentException('No video for this chapter.');
    }
    return value;
  }
}

class _FakeClient implements DownloadClient {
  final Map<String, String> textResponses = {};
  final List<Uri> downloads = [];
  final List<Uri> textFetches = [];

  @override
  Future<void> download(
    Uri url,
    String destination, {
    DownloadProgressCallback? onProgress,
    DownloadCancelToken? cancelToken,
  }) async {
    cancelToken?.throwIfCancelled();
    downloads.add(url);
    onProgress?.call(400, 1000);
    onProgress?.call(1000, 1000);
    cancelToken?.throwIfCancelled();
  }

  @override
  Future<String> fetchText(Uri url, {DownloadCancelToken? cancelToken}) async {
    cancelToken?.throwIfCancelled();
    textFetches.add(url);
    return textResponses[url.toString()] ?? '';
  }
}

class _FakeStorage implements DownloadStorage {
  final Map<String, String> texts = {};
  final List<OfflineChapterManifest> manifests = [];
  final List<String> created = [];
  final List<String> deleted = [];

  @override
  Future<String> chapterDirectory({
    required int libraryId,
    required int chapterId,
  }) async {
    final path = 'downloads/library_$libraryId/chapter_$chapterId';
    created.add(path);
    return path;
  }

  @override
  Future<void> writeText(String path, String contents) async {
    texts[path] = contents;
  }

  @override
  Future<void> writeManifest(
    String directory,
    OfflineChapterManifest manifest,
  ) async {
    manifests.add(manifest);
  }

  @override
  Future<void> deleteDirectory(String directory) async {
    deleted.add(directory);
  }

  @override
  Future<int> sizeOf(String path) async => 0;
}

class _FakePreferences implements DownloadPreferencesStore {
  _FakePreferences(this.value);

  DownloadPreferences value;

  @override
  Future<DownloadPreferences> load() async => value;

  @override
  Future<void> save(DownloadPreferences preferences) async {
    value = preferences;
  }
}

class _FakeNetwork implements NetworkStatusService {
  _FakeNetwork({required this.unmetered});

  bool unmetered;

  @override
  Future<bool> isOnUnmeteredNetwork() async => unmetered;
}

class _RecordingScheduler implements DownloadScheduler {
  int runs = 0;

  @override
  Future<void> requestRun() async {
    runs++;
  }
}
