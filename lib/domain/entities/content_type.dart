/// What kind of content a library entry holds. Drift stores this by name.
enum ContentType {
  manga(label: 'Manga'),
  novel(label: 'Novel'),
  anime(label: 'Anime');

  const ContentType({required this.label});

  final String label;

  bool get isVideo => this == ContentType.anime;
  bool get isText => this == ContentType.novel;
  bool get isImages => this == ContentType.manga;

  /// Best-effort lookup for persisted or user-provided strings.
  static ContentType? fromName(String? value) {
    if (value == null) {
      return null;
    }

    final normalized = value.trim().toLowerCase();
    for (final type in values) {
      if (type.name == normalized || type.label.toLowerCase() == normalized) {
        return type;
      }
    }
    return null;
  }
}
