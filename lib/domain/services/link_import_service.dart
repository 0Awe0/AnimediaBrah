import 'package:animediabrah_extractors/animediabrah_extractors.dart';

import '../entities/chapter.dart';
import '../entities/content_type.dart';
import '../entities/library_entry.dart';
import '../repositories/library_repository.dart';
import 'content_type_detector.dart';

/// A user-facing import failure. [message] is safe to show in a snackbar or
/// sheet without leaking stack traces.
class LinkImportException implements Exception {
  const LinkImportException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// A fetched page checked against the local library but not saved yet.
class LinkImportPreview {
  const LinkImportPreview({
    required this.url,
    required this.title,
    required this.type,
    required this.detection,
    required this.siteName,
    required this.description,
    required this.chapters,
    this.coverUrl,
    this.author,
    this.existingEntryId,
  });

  final Uri url;
  final String title;
  final ContentType type;
  final ContentDetection detection;
  final String siteName;
  final String description;
  final Uri? coverUrl;
  final String? author;
  final List<ChapterDraft> chapters;

  /// Set when the same page is already in the library.
  final int? existingEntryId;

  bool get isUpdate => existingEntryId != null;

  int get chapterCount => chapters.length;
}

/// The saved result of an import.
class LinkImportResult {
  const LinkImportResult({
    required this.entry,
    required this.chapterCount,
    required this.updated,
    this.firstChapterId,
  });

  final LibraryEntry entry;
  final int chapterCount;
  final bool updated;

  /// First saved chapter, so the caller can jump straight into the reader.
  final int? firstChapterId;
}

/// Fetches a page, detects what it contains, and saves it to the library.
///
/// The browser calls [prepare] first so the user can review the title, type,
/// and chapter count, then [commit] if they confirm.
class LinkImportService {
  const LinkImportService({
    required this.registry,
    required this.detector,
    required this.repository,
  });

  final ExtractorRegistry registry;
  final ContentTypeDetector detector;
  final LibraryRepository repository;

  Future<LinkImportPreview> prepare(Uri uri) async {
    _requireWebUri(uri);

    final ExtractedPage page;
    try {
      page = await registry.extract(uri);
    } on ExtractorException catch (error) {
      throw LinkImportException(error.message);
    }

    final detection = detector.detect(page);
    final url = _finalWebUri(uri, page.url);
    final existing = await repository.findEntryByUrl(url.toString());
    final title = _titleFor(page, url);
    final siteName = _siteNameFor(page, url);
    final author = page.author?.trim();

    return LinkImportPreview(
      url: url,
      title: title,
      type: detection.type,
      detection: detection,
      siteName: siteName,
      description: page.description?.trim() ?? '',
      coverUrl: page.coverUrl,
      author: author == null || author.isEmpty ? null : author,
      chapters: _chapterDrafts(page, detection.type),
      existingEntryId: existing?.id,
    );
  }

  Future<LinkImportResult> commit(LinkImportPreview preview) async {
    final draft = LibraryEntry(
      title: preview.title,
      type: preview.type,
      sourceUrl: preview.url.toString(),
      siteName: preview.siteName,
      coverUrl: preview.coverUrl?.toString(),
      description: preview.description,
      author: preview.author,
    );

    final id = await repository.saveEntry(draft);
    await repository.replaceChapters(id, preview.chapters);
    final saved = await repository.findEntry(id) ?? draft.copyWith(id: id);
    final chapters = await repository.chaptersFor(id);

    return LinkImportResult(
      entry: saved,
      chapterCount: preview.chapters.length,
      updated: preview.isUpdate,
      firstChapterId: chapters.isEmpty ? null : chapters.first.id,
    );
  }

  void _requireWebUri(Uri uri) {
    if (!uri.hasScheme ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      throw const LinkImportException(
        "That doesn't look like a web link. Paste an http or https address.",
      );
    }
  }

  /// Prefer the URL after redirects, but only when it is still a web address.
  Uri _finalWebUri(Uri original, Uri finalUri) {
    final candidate = finalUri.hasScheme ? finalUri : original;
    if ((candidate.scheme == 'http' || candidate.scheme == 'https') &&
        candidate.host.isNotEmpty) {
      return candidate;
    }
    return original;
  }

  String _titleFor(ExtractedPage page, Uri url) {
    final title = page.title.trim();
    if (title.isNotEmpty) {
      return title;
    }
    return url.host.replaceFirst(RegExp(r'^www\.'), '');
  }

  String _siteNameFor(ExtractedPage page, Uri url) {
    final declared = page.siteName?.trim() ?? '';
    if (declared.isNotEmpty) {
      return declared;
    }
    return url.host.replaceFirst(RegExp(r'^www\.'), '');
  }

  List<ChapterDraft> _chapterDrafts(ExtractedPage page, ContentType type) {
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
}
