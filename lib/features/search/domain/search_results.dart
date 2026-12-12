import '../../../domain/entities/chapter.dart';
import '../../library/domain/library_item.dart';

/// One chapter matching a search query.
class SearchChapterResult {
  const SearchChapterResult({required this.item, required this.chapter});

  final LibraryItem item;
  final Chapter chapter;
}

/// Titles and chapters matching the current global search query.
class SearchResults {
  const SearchResults({
    required this.query,
    this.titles = const [],
    this.chapters = const [],
    this.sources = const {},
  });

  final String query;
  final List<LibraryItem> titles;
  final List<SearchChapterResult> chapters;
  final Map<Uri, String> sources;

  bool get isActive => query.trim().isNotEmpty;

  bool get isEmpty => titles.isEmpty && chapters.isEmpty && sources.isEmpty;

  int get totalCount => titles.length + chapters.length + sources.length;
}

/// The distinct web origins already saved in this profile's library.
Map<Uri, String> addedSourceLinks(Iterable<LibraryItem> items) {
  final sources = <Uri, String>{};
  for (final item in items) {
    final entry = item.entry;
    final uri = Uri.tryParse(entry.sourceUrl);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty) {
      continue;
    }
    final label = entry.siteName.trim();
    sources.putIfAbsent(
      Uri.parse(uri.origin),
      () => label.isEmpty ? uri.host : label,
    );
  }
  return sources;
}

/// Searches every saved title and its chapters.
///
/// Fields include the title, author, site, category, tags, and description so
/// users can find a story even when they only remember a vibe or a source.
SearchResults searchLibrary(List<LibraryItem> items, String query) {
  final trimmed = query.trim().toLowerCase();
  if (trimmed.isEmpty) {
    return SearchResults(query: query);
  }

  final tokens = trimmed
      .split(RegExp(r'\s+'))
      .where((token) => token.isNotEmpty)
      .toList();

  final scored = <({LibraryItem item, int score})>[];
  final chapters = <SearchChapterResult>[];

  for (final item in items) {
    final entry = item.entry;
    final title = entry.title.toLowerCase();
    final haystack = [
      entry.title,
      entry.author ?? '',
      entry.siteName,
      entry.sourceUrl,
      entry.category ?? '',
      entry.tags.join(' '),
      entry.description,
    ].join(' ').toLowerCase();

    final titleScore = _titleScore(title, trimmed, tokens);
    final fieldMatch = tokens.every(haystack.contains);
    if (titleScore > 0 || fieldMatch) {
      scored.add((item: item, score: titleScore + (fieldMatch ? 1 : 0)));
    }

    for (final chapter in item.chapters) {
      final chapterTitle = chapter.title.toLowerCase();
      if (tokens.every(chapterTitle.contains)) {
        chapters.add(SearchChapterResult(item: item, chapter: chapter));
      }
    }
  }

  scored.sort((a, b) {
    final byScore = b.score.compareTo(a.score);
    if (byScore != 0) {
      return byScore;
    }
    return a.item.entry.title.toLowerCase().compareTo(
      b.item.entry.title.toLowerCase(),
    );
  });
  chapters.sort((a, b) {
    final byTitle = a.item.entry.title.toLowerCase().compareTo(
      b.item.entry.title.toLowerCase(),
    );
    if (byTitle != 0) {
      return byTitle;
    }
    return a.chapter.position.compareTo(b.chapter.position);
  });

  return SearchResults(
    query: query,
    titles: [for (final match in scored.take(60)) match.item],
    chapters: chapters.take(60).toList(growable: false),
    sources: {
      for (final source in addedSourceLinks(items).entries)
        if (tokens.every(
          '${source.value} ${source.key.host}'.toLowerCase().contains,
        ))
          source.key: source.value,
    },
  );
}

int _titleScore(String title, String query, List<String> tokens) {
  if (title == query) {
    return 5;
  }
  if (title.startsWith(query)) {
    return 4;
  }
  if (title.contains(query)) {
    return 3;
  }
  if (tokens.every(title.contains)) {
    return 2;
  }
  return 0;
}
