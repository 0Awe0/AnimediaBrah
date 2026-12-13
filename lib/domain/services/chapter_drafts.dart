import 'package:animediabrah_extractors/animediabrah_extractors.dart';

import '../entities/chapter.dart';
import '../entities/content_type.dart';
import 'import_page_mode.dart';
import 'page_role_detector.dart';

/// Turns an extracted page into chapter drafts using the user's import choice.
///
/// A series page keeps its explicit chapter links. A chapter page becomes one
/// synthetic chapter. A series page with no links stays empty so an import
/// never turns cover images or recommendations into a fake chapter.
List<ChapterDraft> chapterDraftsFor(
  ExtractedPage page,
  ContentType type, {
  ImportPageMode mode = ImportPageMode.auto,
  PageRole role = PageRole.unknown,
}) {
  final resolved = resolveImportMode(page, mode: mode, role: role);
  if (resolved == ImportPageMode.series) {
    return _fromLinks(page);
  }
  return _singleChapter(page, type, role);
}

/// Resolves [ImportPageMode.auto] into the concrete mode for this page.
ImportPageMode resolveImportMode(
  ExtractedPage page, {
  required PageRole role,
  ImportPageMode mode = ImportPageMode.auto,
}) {
  if (mode != ImportPageMode.auto) {
    return mode;
  }

  if (role == PageRole.series) {
    return ImportPageMode.series;
  }
  if (role == PageRole.chapter) {
    return ImportPageMode.singleChapter;
  }

  // An unknown page with a real chapter list is far more likely a series.
  if (page.chapters.isNotEmpty) {
    return ImportPageMode.series;
  }
  return page.hasReadableContent
      ? ImportPageMode.singleChapter
      : ImportPageMode.series;
}

List<ChapterDraft> _fromLinks(ExtractedPage page) {
  return [
    for (final chapter in page.chapters)
      ChapterDraft(
        title: chapter.title,
        number: chapter.number,
        url: chapter.url.toString(),
        thumbnailUrl: chapter.thumbnailUrl?.toString(),
        durationSeconds: chapter.durationSeconds,
      ),
  ];
}

List<ChapterDraft> _singleChapter(
  ExtractedPage page,
  ContentType type,
  PageRole role,
) {
  if (!page.hasImportableContent) {
    return const [];
  }

  // A chapter page already has a name; a series or one-shot page does not.
  final pageTitle = page.title.trim();
  final title = role == PageRole.chapter && pageTitle.isNotEmpty
      ? pageTitle
      : switch (type) {
          ContentType.anime => 'Episode 1',
          ContentType.manga || ContentType.novel => 'Chapter 1',
        };

  return [ChapterDraft(title: title, number: '1', url: page.url.toString())];
}
