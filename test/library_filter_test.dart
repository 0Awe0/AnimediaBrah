import 'package:flutter_test/flutter_test.dart';

import 'package:animediabrah/domain/entities/chapter.dart';
import 'package:animediabrah/domain/entities/content_type.dart';
import 'package:animediabrah/domain/entities/history_entry.dart';
import 'package:animediabrah/domain/entities/library_entry.dart';
import 'package:animediabrah/features/library/domain/library_filter.dart';
import 'package:animediabrah/features/library/domain/library_item.dart';

void main() {
  final now = DateTime(2026, 12, 11, 12);

  LibraryItem item({
    required int id,
    required String title,
    required ContentType type,
    bool favorite = false,
    bool adult = false,
    String? category,
    List<String> tags = const [],
    DateTime? addedAt,
    DateTime? updatedAt,
    List<Chapter> chapters = const [],
    HistoryEntry? history,
  }) {
    return LibraryItem(
      entry: LibraryEntry(
        id: id,
        title: title,
        type: type,
        sourceUrl: 'https://example.com/$id',
        isFavorite: favorite,
        isAdult: adult,
        category: category,
        tags: tags,
        addedAt: addedAt ?? now,
        updatedAt: updatedAt,
      ),
      chapters: chapters,
      history: history,
    );
  }

  Chapter chapter(
    int libraryId, {
    required int id,
    int position = 0,
    bool downloaded = false,
    bool read = false,
  }) {
    return Chapter(
      id: id,
      libraryId: libraryId,
      title: 'Chapter ${position + 1}',
      position: position,
      isDownloaded: downloaded,
      readAt: read ? now : null,
    );
  }

  HistoryEntry history(
    int libraryId, {
    required int chapterId,
    double progress = 0.5,
    bool completed = false,
    DateTime? updatedAt,
  }) {
    return HistoryEntry(
      libraryId: libraryId,
      chapterId: chapterId,
      progress: progress,
      completed: completed,
      updatedAt: updatedAt ?? now,
    );
  }

  final sakura = item(
    id: 1,
    title: 'Sakura Static',
    type: ContentType.manga,
    favorite: true,
    category: 'Romance',
    tags: ['school', 'slow burn'],
    addedAt: now.subtract(const Duration(days: 4)),
    updatedAt: now,
    chapters: [
      chapter(1, id: 11),
      chapter(1, id: 12, position: 1, downloaded: true),
    ],
    history: history(1, chapterId: 11),
  );
  final lantern = item(
    id: 2,
    title: 'Lantern Letters',
    type: ContentType.novel,
    category: 'Cozy',
    tags: ['cozy', 'letters'],
    addedAt: now.subtract(const Duration(days: 2)),
    updatedAt: now.subtract(const Duration(days: 2)),
    chapters: [chapter(2, id: 21)],
  );
  final signal = item(
    id: 3,
    title: 'Night Signal',
    type: ContentType.anime,
    adult: true,
    category: 'Mystery',
    tags: ['cozy'],
    addedAt: now.subtract(const Duration(days: 1)),
    updatedAt: now.subtract(const Duration(days: 3)),
    chapters: [chapter(3, id: 31, read: true)],
    history: history(
      3,
      chapterId: 31,
      progress: 1,
      completed: true,
      updatedAt: now.subtract(const Duration(days: 1)),
    ),
  );
  final items = [sakura, lantern, signal];

  test('tabs filter by content type and favorites', () {
    expect(
      selectLibraryItems(items, const LibrarySelection()).map((i) => i.id),
      [1, 3, 2],
    );
    expect(
      selectLibraryItems(
        items,
        const LibrarySelection(tab: LibraryTab.manga),
      ).map((i) => i.id),
      [1],
    );
    expect(
      selectLibraryItems(
        items,
        const LibrarySelection(tab: LibraryTab.novels),
      ).map((i) => i.id),
      [2],
    );
    expect(
      selectLibraryItems(
        items,
        const LibrarySelection(tab: LibraryTab.anime),
      ).map((i) => i.id),
      [3],
    );
    expect(
      selectLibraryItems(
        items,
        const LibrarySelection(tab: LibraryTab.favorites),
      ).map((i) => i.id),
      [1],
    );
  });

  test('download and progress filters narrow the list', () {
    expect(
      selectLibraryItems(
        items,
        const LibrarySelection(filter: LibraryFilter(downloadedOnly: true)),
      ).map((i) => i.id),
      [1],
    );
    expect(
      selectLibraryItems(
        items,
        const LibrarySelection(filter: LibraryFilter(inProgressOnly: true)),
      ).map((i) => i.id),
      [1],
    );
  });

  test('categories and tags combine as an intersection', () {
    expect(
      selectLibraryItems(
        items,
        const LibrarySelection(filter: LibraryFilter(categories: {'Cozy'})),
      ).map((i) => i.id),
      [2],
    );
    expect(
      selectLibraryItems(
        items,
        const LibrarySelection(filter: LibraryFilter(tags: {'cozy'})),
      ).map((i) => i.id),
      [3, 2],
    );
    expect(
      selectLibraryItems(
        items,
        const LibrarySelection(
          filter: LibraryFilter(categories: {'Cozy'}, tags: {'letters'}),
        ),
      ).map((i) => i.id),
      [2],
    );
    expect(
      selectLibraryItems(
        items,
        const LibrarySelection(
          filter: LibraryFilter(categories: {'Mystery'}, tags: {'letters'}),
        ),
      ),
      isEmpty,
    );
  });

  test('sorting handles activity, added dates, and titles', () {
    expect(
      selectLibraryItems(
        items,
        const LibrarySelection(sort: LibrarySort.recentlyAdded),
      ).map((i) => i.id),
      [3, 2, 1],
    );
    expect(
      selectLibraryItems(
        items,
        const LibrarySelection(sort: LibrarySort.title),
      ).map((i) => i.entry.title),
      ['Lantern Letters', 'Night Signal', 'Sakura Static'],
    );
  });

  test('status labels and resume chapters stay friendly', () {
    expect(sakura.isStarted, isTrue);
    expect(sakura.canContinue, isTrue);
    expect(sakura.chapterCountLabel, '2 chapters');
    expect(sakura.downloadedCount, 1);
    expect(sakura.progress, 0.25);
    expect(sakura.statusLabel, 'Reading Chapter 1 · 50%');
    expect(sakura.resumeChapter!.id, 11);

    expect(signal.isCompleted, isTrue);
    expect(signal.canContinue, isFalse);
    expect(signal.resumeChapter!.id, 31);
    expect(signal.statusLabel, 'Finished · 1 chapter');

    expect(lantern.isStarted, isFalse);
    expect(lantern.progress, 0);
    expect(lantern.statusLabel, '1 chapter');
    expect(lantern.resumeChapter!.id, 21);
  });

  test('manual read marks count as progress without history', () {
    final marked = item(
      id: 6,
      title: 'Marked Only',
      type: ContentType.manga,
      chapters: [
        chapter(6, id: 61, read: true),
        chapter(6, id: 62, position: 1),
        chapter(6, id: 63, position: 2),
      ],
    );

    expect(marked.isStarted, isFalse);
    expect(marked.hasProgress, isTrue);
    expect(marked.canContinue, isFalse);
    expect(marked.readCount, 1);
    expect(marked.statusLabel, 'Read 1 of 3');
    expect(marked.resumeChapter!.id, 62);
    expect(marked.progress, closeTo(1 / 3, 0.0001));
    expect(
      selectLibraryItems(
        [marked],
        const LibrarySelection(filter: LibraryFilter(inProgressOnly: true)),
      ).map((item) => item.id),
      [6],
    );
  });

  test('finishing one chapter does not finish a whole series', () {
    final series = item(
      id: 4,
      title: 'Long Runner',
      type: ContentType.manga,
      chapters: [
        chapter(4, id: 41, read: true),
        chapter(4, id: 42, position: 1),
        chapter(4, id: 43, position: 2),
      ],
      history: history(4, chapterId: 41, progress: 1, completed: true),
    );

    expect(series.isCompleted, isFalse);
    expect(series.readCount, 1);
    expect(series.statusLabel, 'Read 1 of 3');
    expect(series.resumeChapter!.id, 42);
    expect(series.progress, closeTo(1 / 3, 0.0001));

    final finished = item(
      id: 5,
      title: 'All Done',
      type: ContentType.manga,
      chapters: [
        chapter(5, id: 51, read: true),
        chapter(5, id: 52, position: 1, read: true),
      ],
      history: history(5, chapterId: 52, progress: 1, completed: true),
    );

    expect(finished.isCompleted, isTrue);
    expect(finished.progress, 1);
    expect(finished.statusLabel, 'Finished · 2 chapters');
    expect(finished.resumeChapter!.id, 52);
  });

  test('collects unique sorted categories and tags', () {
    expect(libraryCategories(items), ['Cozy', 'Mystery', 'Romance']);
    expect(libraryTags(items), ['cozy', 'letters', 'school', 'slow burn']);
  });
}
