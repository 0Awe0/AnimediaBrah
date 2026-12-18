import '../../../domain/entities/content_type.dart';
import 'library_item.dart';

/// The top-level library tabs. Chips inside the filter sheet narrow the list
/// further.
enum LibraryTab {
  all('All'),
  manga('Manga'),
  novels('Novels'),
  anime('Anime'),
  favorites('Favorites');

  const LibraryTab(this.label);

  final String label;

  bool matches(LibraryItem item) {
    return switch (this) {
      LibraryTab.all => true,
      LibraryTab.manga => item.entry.type == ContentType.manga,
      LibraryTab.novels => item.entry.type == ContentType.novel,
      LibraryTab.anime => item.entry.type == ContentType.anime,
      LibraryTab.favorites => item.entry.isFavorite,
    };
  }
}

/// Ordering options offered by the filter sheet.
enum LibrarySort {
  recentlyActive('Recently active'),
  recentlyAdded('Recently added'),
  title('Title A–Z');

  const LibrarySort(this.label);

  final String label;
}

/// Category, tag, and status filters. Empty sets mean "show everything".
class LibraryFilter {
  const LibraryFilter({
    this.categories = const {},
    this.tags = const {},
    this.downloadedOnly = false,
    this.inProgressOnly = false,
  });

  final Set<String> categories;
  final Set<String> tags;
  final bool downloadedOnly;
  final bool inProgressOnly;

  bool get isActive =>
      categories.isNotEmpty ||
      tags.isNotEmpty ||
      downloadedOnly ||
      inProgressOnly;

  int get activeCount =>
      categories.length +
      tags.length +
      (downloadedOnly ? 1 : 0) +
      (inProgressOnly ? 1 : 0);

  LibraryFilter copyWith({
    Set<String>? categories,
    Set<String>? tags,
    bool? downloadedOnly,
    bool? inProgressOnly,
  }) {
    return LibraryFilter(
      categories: categories ?? this.categories,
      tags: tags ?? this.tags,
      downloadedOnly: downloadedOnly ?? this.downloadedOnly,
      inProgressOnly: inProgressOnly ?? this.inProgressOnly,
    );
  }

  bool matches(LibraryItem item) {
    if (downloadedOnly && !item.hasDownloads) {
      return false;
    }
    if (inProgressOnly && (!item.hasProgress || item.isCompleted)) {
      return false;
    }

    final category = item.entry.category;
    if (categories.isNotEmpty &&
        (category == null || !categories.contains(category))) {
      return false;
    }

    if (tags.isNotEmpty && !item.entry.tags.any(tags.contains)) {
      return false;
    }

    return true;
  }
}

/// The complete list configuration: tab, filters, and sort order.
class LibrarySelection {
  const LibrarySelection({
    this.tab = LibraryTab.all,
    this.filter = const LibraryFilter(),
    this.sort = LibrarySort.recentlyActive,
  });

  final LibraryTab tab;
  final LibraryFilter filter;
  final LibrarySort sort;

  LibrarySelection copyWith({
    LibraryTab? tab,
    LibraryFilter? filter,
    LibrarySort? sort,
  }) {
    return LibrarySelection(
      tab: tab ?? this.tab,
      filter: filter ?? this.filter,
      sort: sort ?? this.sort,
    );
  }
}

/// Applies a [LibrarySelection] and returns a new, sorted list.
List<LibraryItem> selectLibraryItems(
  List<LibraryItem> items,
  LibrarySelection selection,
) {
  final selected = [
    for (final item in items)
      if (selection.tab.matches(item) && selection.filter.matches(item)) item,
  ];

  selected.sort((a, b) {
    switch (selection.sort) {
      case LibrarySort.recentlyActive:
        final byActivity = b.activityAt.compareTo(a.activityAt);
        if (byActivity != 0) {
          return byActivity;
        }
        break;
      case LibrarySort.recentlyAdded:
        final byAdded = b.addedAt.compareTo(a.addedAt);
        if (byAdded != 0) {
          return byAdded;
        }
        break;
      case LibrarySort.title:
        break;
    }
    return a.entry.title.toLowerCase().compareTo(b.entry.title.toLowerCase());
  });

  return selected;
}

/// Categories present in the library, sorted for stable chips.
List<String> libraryCategories(List<LibraryItem> items) {
  final values = <String>{
    for (final item in items)
      if (item.entry.category?.trim().isNotEmpty ?? false)
        item.entry.category!.trim(),
  };
  return values.toList()..sort();
}

/// Tags present in the library, sorted for stable chips.
List<String> libraryTags(List<LibraryItem> items) {
  final values = <String>{
    for (final item in items)
      for (final tag in item.entry.tags)
        if (tag.trim().isNotEmpty) tag.trim(),
  };
  return values.toList()..sort();
}
