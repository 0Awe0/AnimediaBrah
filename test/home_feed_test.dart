import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:animediabrah/app/providers.dart';
import 'package:animediabrah/core/database/app_database.dart';
import 'package:animediabrah/data/repositories/drift_library_repository.dart';
import 'package:animediabrah/domain/entities/chapter.dart';
import 'package:animediabrah/domain/entities/content_type.dart';
import 'package:animediabrah/domain/entities/library_entry.dart';
import 'package:animediabrah/features/home/presentation/home_preview.dart';

Future<HomeFeed> _waitForFeed(
  ProviderContainer container, {
  bool Function(HomeFeed feed)? matches,
}) async {
  final completer = Completer<HomeFeed>();
  final subscription = container.listen(homeFeedProvider, (_, next) {
    final feed = next.asData?.value;
    if (feed == null || completer.isCompleted) {
      return;
    }
    if (matches == null || matches(feed)) {
      completer.complete(feed);
    }
  }, fireImmediately: true);
  try {
    return await completer.future.timeout(const Duration(seconds: 5));
  } finally {
    subscription.close();
  }
}

void main() {
  late AppDatabase db;
  late DriftLibraryRepository repository;
  late ProviderContainer container;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repository = DriftLibraryRepository(db);
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        libraryRepositoryProvider.overrideWithValue(repository),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<int> addTitle(String title, int chapterCount) async {
    final id = await repository.saveEntry(
      LibraryEntry(
        title: title,
        type: ContentType.manga,
        sourceUrl: 'https://example.com/${title.toLowerCase()}',
      ),
    );
    await repository.replaceChapters(id, [
      for (var index = 0; index < chapterCount; index++)
        ChapterDraft(title: 'Chapter ${index + 1}', number: '${index + 1}'),
    ]);
    return id;
  }

  test('home continue ignores manual read marks and finished titles', () async {
    final markedId = await addTitle('Marked Only', 2);
    final markedChapters = await repository.chaptersFor(markedId);
    await repository.setChaptersCompleted(markedId, {
      markedChapters.first.id!,
    }, completed: true);

    final readId = await addTitle('Read In Progress', 2);
    final readChapters = await repository.chaptersFor(readId);
    await repository.saveProgress(
      libraryId: readId,
      chapterId: readChapters.first.id!,
      progress: 0.4,
    );

    final finishedId = await addTitle('Finished', 1);
    final finishedChapters = await repository.chaptersFor(finishedId);
    await repository.saveProgress(
      libraryId: finishedId,
      chapterId: finishedChapters.single.id!,
      progress: 1,
      completed: true,
    );

    final feed = await _waitForFeed(container);

    expect(feed.featured?.title, 'Read In Progress');
    expect(feed.continueItems.map((item) => item.title).toList(), [
      'Read In Progress',
    ]);

    await repository.clearHistoryFor(readId);
    final cleared = await _waitForFeed(
      container,
      matches: (feed) => feed.continueItems.isEmpty,
    );
    expect(cleared.featured, isNull);
  });

  test(
    'marking every chapter read removes a title from home continue',
    () async {
      final id = await addTitle('Read Then Marked', 2);
      final chapters = await repository.chaptersFor(id);
      await repository.saveProgress(
        libraryId: id,
        chapterId: chapters.first.id!,
        progress: 0.4,
      );

      final started = await _waitForFeed(container);
      expect(started.continueItems.map((item) => item.title).toList(), [
        'Read Then Marked',
      ]);

      await repository.setChaptersCompleted(
        id,
        chapters.map((chapter) => chapter.id!).toSet(),
        completed: true,
      );
      final finished = await _waitForFeed(
        container,
        matches: (feed) => feed.continueItems.isEmpty,
      );
      expect(finished.featured, isNull);
    },
  );
}
