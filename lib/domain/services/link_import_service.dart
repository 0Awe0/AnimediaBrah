import 'package:animediabrah_extractors/animediabrah_extractors.dart';

import '../entities/chapter.dart';
import '../entities/content_type.dart';
import '../entities/library_entry.dart';
import '../repositories/library_repository.dart';
import 'browser_page_snapshot.dart';
import 'chapter_drafts.dart';
import 'content_type_detector.dart';
import 'import_page_mode.dart';
import 'page_role_detector.dart';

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
    required this.pageRole,
    required this.page,
    required this.siteName,
    required this.description,
    required this.chapters,
    this.coverUrl,
    this.author,
    this.existingEntryId,
    this.usedRenderedPage = false,
  });

  final Uri url;
  final String title;
  final ContentType type;
  final ContentDetection detection;
  final PageRoleDetection pageRole;
  final ExtractedPage page;
  final String siteName;
  final String description;
  final Uri? coverUrl;
  final String? author;
  final List<ChapterDraft> chapters;

  /// Set when the same page is already in the library.
  final int? existingEntryId;

  /// True when the preview came from the page already open in the browser.
  final bool usedRenderedPage;

  bool get isUpdate => existingEntryId != null;

  int get chapterCount => chapters.length;

  bool get hasChapterLinks => page.chapters.isNotEmpty;

  bool get hasReadablePage => page.hasReadableContent;

  /// The mode chosen automatically from page signals.
  ImportPageMode get defaultMode =>
      resolveImportMode(page, role: pageRole.role);

  /// Resolves [mode], including [ImportPageMode.auto], for this page.
  ImportPageMode resolvedMode(ImportPageMode mode) =>
      resolveImportMode(page, mode: mode, role: pageRole.role);

  /// Whether the page can import as either one chapter or a chapter list, so
  /// the user can meaningfully choose. A one-shot series page with readable
  /// content also qualifies, since it should be saved as its own chapter.
  bool get hasModeChoice =>
      hasChapterLinks || hasReadablePage || page.hasEmbeddedPlayer;

  List<ChapterDraft> chaptersFor(ImportPageMode mode) {
    return chapterDraftsFor(page, type, mode: mode, role: pageRole.role);
  }

  bool canCommit(ContentType type, ImportPageMode mode) {
    final drafts = chaptersFor(mode);
    if (drafts.isEmpty) {
      return false;
    }

    final resolved = resolveImportMode(page, mode: mode, role: pageRole.role);
    if (resolved == ImportPageMode.series) {
      return true;
    }

    return _singleContentFor(type);
  }

  List<String> warningsFor(ContentType type, ImportPageMode mode) {
    final resolved = resolveImportMode(page, mode: mode, role: pageRole.role);
    final drafts = chaptersFor(mode);

    if (resolved == ImportPageMode.series) {
      if (drafts.isEmpty) {
        return const [
          'No chapter list was found on this page. Open a chapter in the '
              'browser and add that page, or add this page as one chapter if '
              'it is a one-shot.',
        ];
      }
      return const [];
    }

    if (drafts.isEmpty) {
      return const [
        "This page doesn't have readable content to save as a chapter yet.",
      ];
    }

    return switch (type) {
      ContentType.manga when page.imageUrls.isEmpty => const [
        'No page images were found on this page, so the manga reader would be '
            'empty.',
      ],
      ContentType.novel when (page.textContent?.trim().length ?? 0) < 80 =>
        const [
          'No readable text was found on this page, so the novel reader would '
              'be empty.',
        ],
      ContentType.anime when page.video == null && page.hasEmbeddedPlayer =>
        const [
          'This page uses an embedded player, so the app will offer to open it '
              'in the browser instead of playing it inline.',
        ],
      ContentType.anime when page.video == null => const [
        'No playable video was found on this page. If it uses an embedded '
            'player, open the page in the browser to watch.',
      ],
      _ => const [],
    };
  }

  bool _singleContentFor(ContentType type) {
    return switch (type) {
      ContentType.manga => page.imageUrls.isNotEmpty,
      ContentType.novel => (page.textContent?.trim().length ?? 0) >= 80,
      ContentType.anime => page.video != null || page.hasEmbeddedPlayer,
    };
  }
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
/// page role, and chapter count, then [commit] with any corrections.
class LinkImportService {
  const LinkImportService({
    required this.registry,
    required this.detector,
    required this.repository,
    this.roleDetector = const PageRoleDetector(),
  });

  final ExtractorRegistry registry;
  final ContentTypeDetector detector;
  final LibraryRepository repository;
  final PageRoleDetector roleDetector;

  Future<LinkImportPreview> prepare(
    Uri uri, {
    BrowserPageSnapshot? snapshot,
  }) async {
    _requireWebUri(uri);

    var usedRenderedPage = false;
    ExtractedPage? page;

    if (snapshot != null &&
        snapshot.hasContent &&
        _sameSite(uri, snapshot.url)) {
      try {
        page = GenericHtmlExtractor().parseHtml(
          snapshot.html,
          _finalWebUri(uri, snapshot.url),
        );
        usedRenderedPage =
            page.chapters.isNotEmpty || page.hasImportableContent;
      } on Object {
        page = null;
      }
      if (usedRenderedPage == false) {
        page = null;
      }
    }

    if (page == null) {
      try {
        page = await registry.extract(uri);
      } on ExtractorException catch (error) {
        throw LinkImportException(error.message);
      }
    }

    final detection = detector.detect(page);
    final pageRole = roleDetector.detect(page);
    final mode = resolveImportMode(page, role: pageRole.role);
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
      pageRole: pageRole,
      page: page,
      siteName: siteName,
      description: page.description?.trim() ?? '',
      coverUrl: page.coverUrl,
      author: author == null || author.isEmpty ? null : author,
      chapters: chapterDraftsFor(
        page,
        detection.type,
        mode: mode,
        role: pageRole.role,
      ),
      existingEntryId: existing?.id,
      usedRenderedPage: usedRenderedPage,
    );
  }

  Future<LinkImportResult> commit(
    LinkImportPreview preview, {
    ContentType? type,
    ImportPageMode mode = ImportPageMode.auto,
  }) async {
    final selectedType = type ?? preview.type;
    if (!preview.canCommit(selectedType, mode)) {
      throw LinkImportException(_emptyMessage(preview, mode));
    }

    final chapters = preview.chaptersFor(mode);
    final draft = LibraryEntry(
      title: preview.title,
      type: selectedType,
      sourceUrl: preview.url.toString(),
      siteName: preview.siteName,
      coverUrl: preview.coverUrl?.toString(),
      description: preview.description,
      author: preview.author,
    );

    final id = await repository.saveEntry(draft);
    if (preview.resolvedMode(mode) == ImportPageMode.series) {
      await repository.mergeChapters(id, chapters);
    } else {
      await repository.replaceChapters(id, chapters);
    }
    final saved = await repository.findEntry(id) ?? draft.copyWith(id: id);
    final savedChapters = await repository.chaptersFor(id);

    return LinkImportResult(
      entry: saved,
      chapterCount: chapters.length,
      updated: preview.isUpdate,
      firstChapterId: savedChapters.isEmpty ? null : savedChapters.first.id,
    );
  }

  String _emptyMessage(LinkImportPreview preview, ImportPageMode mode) {
    final resolved = resolveImportMode(
      preview.page,
      mode: mode,
      role: preview.pageRole.role,
    );
    if (resolved == ImportPageMode.series) {
      return 'No chapter list was found on this page. Open a chapter in the '
          'browser and add that page instead.';
    }
    return "This page doesn't have content for the selected reader. Choose a "
        'different type or open the chapter in the browser.';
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

  /// True when both addresses point at the same site, allowing `www.` drift.
  bool _sameSite(Uri requested, Uri captured) {
    String host(Uri uri) =>
        uri.host.toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
    return host(requested) == host(captured);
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
}
