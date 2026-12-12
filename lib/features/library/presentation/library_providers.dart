import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../domain/entities/chapter.dart';
import '../../../domain/entities/history_entry.dart';
import '../../../domain/entities/library_entry.dart';
import '../domain/library_item.dart';

/// Every saved title, most recently updated first.
final libraryEntriesProvider = StreamProvider<List<LibraryEntry>>((ref) {
  return ref.watch(libraryRepositoryProvider).watchLibrary();
});

/// Every chapter in the library, used for counts and offline badges.
final libraryChaptersProvider = StreamProvider<List<Chapter>>((ref) {
  return ref.watch(libraryRepositoryProvider).watchAllChapters();
});

/// Reading and watching progress across the whole library.
final libraryHistoryProvider = StreamProvider<List<HistoryEntry>>((ref) {
  return ref.watch(libraryRepositoryProvider).watchHistory();
});

/// Joins entries, chapters, and history into card-ready [LibraryItem]s.
///
/// Every source is a stream, so finishing a chapter or a download updates the
/// matching card without a manual refresh.
final libraryOverviewProvider = Provider<AsyncValue<List<LibraryItem>>>((ref) {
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

  final chaptersByLibrary = <int, List<Chapter>>{};
  for (final chapter in chapterList) {
    chaptersByLibrary.putIfAbsent(chapter.libraryId, () => []).add(chapter);
  }

  final historyByLibrary = <int, HistoryEntry>{};
  for (final entry in historyList) {
    historyByLibrary.putIfAbsent(entry.libraryId, () => entry);
  }

  return AsyncValue.data([
    for (final entry in entryList)
      if (entry.id != null && (showAdult || !entry.isAdult))
        LibraryItem(
          entry: entry,
          chapters: chaptersByLibrary[entry.id] ?? const [],
          history: historyByLibrary[entry.id],
        ),
  ]);
});
