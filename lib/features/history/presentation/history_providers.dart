import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/theme_controller.dart';
import '../../../domain/entities/chapter.dart';
import '../../../domain/entities/library_entry.dart';
import '../../library/presentation/library_providers.dart';
import '../domain/history_item.dart';

/// Every history row, newest first, joined with titles and chapters.
final historyItemsProvider = Provider<AsyncValue<List<HistoryItem>>>((ref) {
  final showAdult = ref.watch(showAdultContentProvider);
  final entries = ref.watch(libraryEntriesProvider);
  final chapters = ref.watch(libraryChaptersProvider);
  final history = ref.watch(libraryHistoryProvider);

  for (final source in [entries, chapters, history]) {
    if (source.hasError) {
      return AsyncValue.error(
        source.error!,
        source.stackTrace ?? StackTrace.current,
      );
    }
  }

  final entryList = entries.asData?.value;
  final chapterList = chapters.asData?.value;
  final historyList = history.asData?.value;
  if (entryList == null || chapterList == null || historyList == null) {
    return const AsyncValue.loading();
  }

  final entriesById = <int, LibraryEntry>{
    for (final entry in entryList)
      if (entry.id != null && (showAdult || !entry.isAdult)) entry.id!: entry,
  };
  final chaptersById = <int, Chapter>{
    for (final chapter in chapterList)
      if (chapter.id != null) chapter.id!: chapter,
  };

  final items = <HistoryItem>[];
  for (final record in historyList) {
    final entry = entriesById[record.libraryId];
    if (entry == null) {
      continue;
    }
    items.add(
      HistoryItem(
        entry: entry,
        chapter: chaptersById[record.chapterId],
        history: record,
      ),
    );
  }

  items.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  return AsyncValue.data(items);
});

/// Convenience for tests and copy: unique titles touched recently.
int touchedTitleCount(List<HistoryItem> items) {
  return {for (final item in items) item.libraryId}.length;
}
