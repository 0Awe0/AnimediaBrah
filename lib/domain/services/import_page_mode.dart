/// How an imported page should become a library entry.
enum ImportPageMode {
  /// Let the page-role detector choose.
  auto(label: 'Auto'),

  /// Treat the page itself as one chapter or episode.
  singleChapter(label: 'One chapter'),

  /// Read chapter or episode links from the page.
  series(label: 'Chapter list');

  const ImportPageMode({required this.label});

  final String label;
}
