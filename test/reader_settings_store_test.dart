import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:flutter_test/flutter_test.dart';

import 'package:animediabrah/core/storage/reader_settings_store.dart';
import 'package:animediabrah/domain/entities/reader_settings.dart';

void main() {
  late Directory temp;
  late File file;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('animediabrah-settings-');
    file = File(p.join(temp.path, 'reader_settings.json'));
  });

  tearDown(() => temp.delete(recursive: true));

  test('missing settings fall back to defaults', () async {
    final store = ReaderSettingsStore(file: file);
    final settings = await store.load();

    expect(settings.mangaLayout, MangaLayout.vertical);
    expect(settings.novelTheme, NovelTheme.softDark);
    expect(settings.brightness, 1);
    expect(settings.chapterOrder, ChapterOrder.latestFirst);
  });

  test('chapter order toggles and keeps canonical indices', () {
    expect(ChapterOrder.latestFirst.toggled, ChapterOrder.oldestFirst);
    expect(ChapterOrder.oldestFirst.toggled, ChapterOrder.latestFirst);
    expect(ChapterOrder.latestFirst.displayIndices(3), [2, 1, 0]);
    expect(ChapterOrder.oldestFirst.displayIndices(3), [0, 1, 2]);
  });

  test('saved settings round-trip', () async {
    final store = ReaderSettingsStore(file: file);
    const saved = ReaderSettings(
      mangaLayout: MangaLayout.double,
      direction: ReadingDirection.rightToLeft,
      fit: ReaderFit.height,
      brightness: 0.7,
      nightPages: true,
      doubleTapZoom: false,
      preloadPages: false,
      tapZoneAction: TapZoneAction.toggleControls,
      novelTheme: NovelTheme.sepia,
      novelMode: NovelMode.paged,
      novelFontFamily: 'Merriweather',
      novelFontSize: 22,
      novelLineHeight: 1.9,
      novelMargin: 36,
      chapterOrder: ChapterOrder.oldestFirst,
    );

    await store.save(saved);
    final loaded = await store.load();

    expect(loaded.mangaLayout, MangaLayout.double);
    expect(loaded.direction, ReadingDirection.rightToLeft);
    expect(loaded.fit, ReaderFit.height);
    expect(loaded.brightness, 0.7);
    expect(loaded.nightPages, isTrue);
    expect(loaded.doubleTapZoom, isFalse);
    expect(loaded.preloadPages, isFalse);
    expect(loaded.tapZoneAction, TapZoneAction.toggleControls);
    expect(loaded.novelTheme, NovelTheme.sepia);
    expect(loaded.novelMode, NovelMode.paged);
    expect(loaded.novelFontFamily, 'Merriweather');
    expect(loaded.novelFontSize, 22);
    expect(loaded.novelLineHeight, 1.9);
    expect(loaded.novelMargin, 36);
    expect(loaded.chapterOrder, ChapterOrder.oldestFirst);
  });

  test('corrupt settings fall back to defaults', () async {
    await file.writeAsString('{not json');
    final store = ReaderSettingsStore(file: file);

    expect((await store.load()).mangaLayout, MangaLayout.vertical);
  });

  test('unknown enum names and out-of-range numbers are repaired', () async {
    await file.writeAsString(
      '{"mangaLayout":"hologram","brightness":9,'
      '"novelFontSize":2,"novelLineHeight":9,"tapZoneAction":"dance",'
      '"chapterOrder":"sideways"}',
    );
    final store = ReaderSettingsStore(file: file);
    final settings = await store.load();

    expect(settings.mangaLayout, MangaLayout.vertical);
    expect(settings.brightness, 1);
    expect(settings.novelFontSize, 14);
    expect(settings.novelLineHeight, 2.2);
    expect(settings.tapZoneAction, TapZoneAction.turnPage);
    expect(settings.chapterOrder, ChapterOrder.latestFirst);
  });
}
