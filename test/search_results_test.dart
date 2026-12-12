import 'package:flutter_test/flutter_test.dart';

import 'package:animediabrah/domain/entities/chapter.dart';
import 'package:animediabrah/domain/entities/content_type.dart';
import 'package:animediabrah/domain/entities/library_entry.dart';
import 'package:animediabrah/features/library/domain/library_item.dart';
import 'package:animediabrah/features/search/domain/search_results.dart';

LibraryItem item({
  int id = 1,
  required String title,
  ContentType type = ContentType.manga,
  String author = '',
  String site = 'Example Source',
  String category = '',
  List<String> tags = const [],
  String description = '',
  List<Chapter> chapters = const [],
}) {
  return LibraryItem(
    entry: LibraryEntry(
      id: id,
      title: title,
      type: type,
      sourceUrl: 'https://example.com/$id',
      author: author.isEmpty ? null : author,
      siteName: site,
      category: category.isEmpty ? null : category,
      tags: tags,
      description: description,
    ),
    chapters: chapters,
  );
}

void main() {
  final library = [
    item(
      id: 1,
      title: 'Sakura Static',
      category: 'Romance',
      tags: ['school', 'slow burn'],
      description: 'A quiet story about radio waves and first love.',
      chapters: const [
        Chapter(
          id: 10,
          libraryId: 1,
          title: 'Chapter 1: First Signal',
          position: 0,
        ),
        Chapter(id: 11, libraryId: 1, title: 'Chapter 2: Static', position: 1),
      ],
    ),
    item(
      id: 2,
      title: 'Lantern Letters',
      type: ContentType.novel,
      author: 'Mika Aoki',
      category: 'Cozy',
      chapters: const [
        Chapter(id: 20, libraryId: 2, title: 'Prologue', position: 0),
      ],
    ),
    item(
      id: 3,
      title: 'Night Signal',
      type: ContentType.anime,
      site: 'Moonbeams',
      tags: ['mystery'],
    ),
  ];

  test('an empty query is inactive and matches nothing', () {
    final results = searchLibrary(library, '   ');

    expect(results.isActive, isFalse);
    expect(results.isEmpty, isTrue);
    expect(results.totalCount, 0);
  });

  test('finds titles regardless of case', () {
    final results = searchLibrary(library, 'SAKURA');

    expect(results.titles, hasLength(1));
    expect(results.titles.single.entry.title, 'Sakura Static');
  });

  test('ranks exact and prefix title matches above field matches', () {
    final ranked = [
      item(id: 3, title: 'Night Signal'),
      item(id: 1, title: 'Signal'),
      item(id: 2, title: 'Signal Lost'),
    ];

    expect(
      searchLibrary(
        ranked,
        'signal',
      ).titles.map((item) => item.entry.title).toList(),
      ['Signal', 'Signal Lost', 'Night Signal'],
    );
  });

  test('matches authors, categories, tags, sources, and descriptions', () {
    expect(searchLibrary(library, 'mika').titles.single.id, 2);
    expect(searchLibrary(library, 'cozy').titles.single.id, 2);
    expect(searchLibrary(library, 'slow burn').titles.single.id, 1);
    expect(searchLibrary(library, 'moonbeams').titles.single.id, 3);
    expect(searchLibrary(library, 'radio').titles.single.id, 1);
  });

  test('finds matching chapters with their parent title', () {
    final results = searchLibrary(library, 'chapter');

    expect(results.titles, isEmpty);
    expect(results.chapters, hasLength(2));
    expect(results.chapters.first.item.entry.title, 'Sakura Static');
    expect(results.chapters.first.chapter.title, contains('Chapter 1'));
  });

  test('every token has to match somewhere', () {
    expect(searchLibrary(library, 'sakura school').titles, hasLength(1));
    expect(searchLibrary(library, 'sakura mystery').titles, isEmpty);
  });

  test('returns nothing when no title or chapter matches', () {
    final results = searchLibrary(library, 'starlight');

    expect(results.isEmpty, isTrue);
    expect(results.totalCount, 0);
  });
}
