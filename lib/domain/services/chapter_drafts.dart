import 'package:animediabrah_extractors/animediabrah_extractors.dart';

import '../entities/chapter.dart';
import '../entities/content_type.dart';

/// Turns an extracted page into chapter drafts using the same rules as import.
///
/// A page with explicit chapter links keeps them. A single readable page
/// becomes one synthetic chapter, and pages with nothing readable stay empty so
/// an update check never wipes out a saved chapter list.
List<ChapterDraft> chapterDraftsFor(ExtractedPage page, ContentType type) {
  if (page.chapters.isNotEmpty) {
    return [
      for (final chapter in page.chapters)
        ChapterDraft(
          title: chapter.title,
          number: chapter.number,
          url: chapter.url.toString(),
          durationSeconds: chapter.durationSeconds,
        ),
    ];
  }

  if (page.hasReadableContent) {
    return [
      ChapterDraft(
        title: switch (type) {
          ContentType.anime => 'Episode 1',
          ContentType.manga || ContentType.novel => 'Chapter 1',
        },
        number: '1',
        url: page.url.toString(),
      ),
    ];
  }

  return const [];
}
