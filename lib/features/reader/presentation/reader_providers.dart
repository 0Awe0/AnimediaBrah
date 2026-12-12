import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../domain/entities/bookmark.dart';
import '../../../domain/entities/chapter.dart';
import '../../../domain/entities/history_entry.dart';
import '../../../domain/entities/library_entry.dart';

/// Everything the reader screens need for one saved chapter.
class ReaderSession {
  const ReaderSession({
    required this.entry,
    required this.chapter,
    required this.chapters,
    this.resumeProgress,
  });

  final LibraryEntry entry;
  final Chapter chapter;
  final List<Chapter> chapters;

  /// Saved progress for this exact chapter, when the user has read it before.
  final double? resumeProgress;

  int get chapterIndex {
    final index = chapters.indexWhere((item) => item.id == chapter.id);
    return index < 0 ? 0 : index;
  }

  Chapter? get previousChapter {
    final index = chapterIndex;
    return index > 0 ? chapters[index - 1] : null;
  }

  Chapter? get nextChapter {
    final index = chapterIndex;
    return index >= 0 && index + 1 < chapters.length
        ? chapters[index + 1]
        : null;
  }
}

/// A reader request that cannot be fulfilled, with a message safe to show.
class ReaderSessionException implements Exception {
  const ReaderSessionException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Loads the chapter, its parent title, and the chapter list.
final readerSessionProvider = FutureProvider.autoDispose
    .family<ReaderSession, int>((ref, chapterId) async {
      final repository = ref.watch(libraryRepositoryProvider);
      final showAdult = ref.watch(showAdultContentProvider);
      final chapter = await repository.findChapter(chapterId);
      if (chapter == null) {
        throw const ReaderSessionException(
          "That chapter isn't in your library anymore. Add the page again to "
          'keep reading.',
        );
      }

      final entry = await repository.findEntry(chapter.libraryId);
      if (entry == null) {
        throw const ReaderSessionException(
          "This title isn't in your library anymore. Add the page again to "
          'keep reading.',
        );
      }
      if (entry.isAdult && !showAdult) {
        throw const ReaderSessionException(
          'This title is hidden by your profile settings.',
        );
      }

      final chapters = await repository.chaptersFor(entry.id!);
      final HistoryEntry? history = await repository.historyForChapter(
        entry.id!,
        chapterId,
      );

      return ReaderSession(
        entry: entry,
        chapter: chapter,
        chapters: chapters,
        resumeProgress: history?.progress,
      );
    });

/// Bookmarks for one library entry, newest first.
///
/// A one-shot query rather than a stream: readers invalidate it after saving
/// or deleting a bookmark, which keeps widget tests free of database
/// subscription timers.
final bookmarksProvider = FutureProvider.autoDispose
    .family<List<Bookmark>, int>((ref, libraryId) {
      return ref.watch(libraryRepositoryProvider).bookmarksFor(libraryId);
    });
