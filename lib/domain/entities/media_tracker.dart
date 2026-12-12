import 'content_type.dart';

enum MediaTracker {
  aniList('AniList', 'anilist.co'),
  myAnimeList('MyAnimeList', 'myanimelist.net'),
  mangaUpdates('MangaUpdates', 'mangaupdates.com');

  const MediaTracker(this.label, this.host);

  final String label;
  final String host;

  bool supports(ContentType type) =>
      this != MediaTracker.mangaUpdates || !type.isVideo;

  Uri search(String title, ContentType type) {
    final category = type.isVideo ? 'anime' : 'manga';
    return switch (this) {
      MediaTracker.aniList => Uri.https(host, '/search/$category', {
        'search': title,
      }),
      MediaTracker.myAnimeList => Uri.https(host, '/$category.php', {
        'q': title,
        'cat': category,
      }),
      MediaTracker.mangaUpdates => Uri.https('www.$host', '/series', {
        'search': title,
      }),
    };
  }

  Uri? titleUrl(String input, ContentType type) {
    final uri = Uri.tryParse(input.trim());
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.userInfo.isNotEmpty ||
        uri.port != 443 ||
        (uri.host != host && uri.host != 'www.$host') ||
        !supports(type) ||
        uri.pathSegments.length < 2) {
      return null;
    }
    final category = this == MediaTracker.mangaUpdates
        ? 'series'
        : type.isVideo
        ? 'anime'
        : 'manga';
    return uri.pathSegments.first == category ? uri : null;
  }
}
