import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_icons.dart';
import '../../../core/widgets/content_artwork.dart';
import '../../../domain/entities/chapter.dart';
import '../../library/domain/library_item.dart';
import '../../library/presentation/library_providers.dart';

/// Content kinds the home feed can show. Real domain entities arrive in
/// phase 2; this preview keeps the phase 1 layout honest and testable.
enum HomeContentType {
  manga('Manga', AppIcons.image),
  novel('Novel', AppIcons.bookOpen),
  anime('Anime', AppIcons.television);

  const HomeContentType(this.label, this.icon);

  final String label;
  final IconData icon;
}

class HomeItem {
  const HomeItem({
    required this.title,
    required this.type,
    required this.chapter,
    required this.colors,
    this.progress,
    this.badge,
    this.downloaded = false,
    this.chapterId,
    this.libraryId,
    this.coverUrl,
    this.thumbnailUrl,
  });

  final String title;
  final HomeContentType type;
  final String chapter;
  final List<Color> colors;
  final double? progress;
  final String? badge;
  final bool downloaded;
  final int? chapterId;
  final int? libraryId;
  final String? coverUrl;
  final String? thumbnailUrl;

  /// Chapter art when the site provides it, otherwise the series cover.
  String? get artworkUrl {
    final thumbnail = thumbnailUrl?.trim();
    if (thumbnail != null && thumbnail.isNotEmpty) return thumbnail;
    final cover = coverUrl?.trim();
    return cover == null || cover.isEmpty ? null : cover;
  }
}

class FeaturedItem {
  const FeaturedItem({
    required this.title,
    required this.episodeLabel,
    required this.meta,
    required this.type,
    required this.colors,
    this.chapterId,
    this.coverUrl,
    this.thumbnailUrl,
  });

  final String title;
  final String episodeLabel;
  final String meta;
  final HomeContentType type;
  final List<Color> colors;
  final int? chapterId;
  final String? coverUrl;
  final String? thumbnailUrl;

  String? get artworkUrl {
    final thumbnail = thumbnailUrl?.trim();
    if (thumbnail != null && thumbnail.isNotEmpty) return thumbnail;
    final cover = coverUrl?.trim();
    return cover == null || cover.isEmpty ? null : cover;
  }
}

class HomeFeed {
  const HomeFeed({
    this.featured,
    this.continueItems = const [],
    this.newChapters = const [],
    this.downloaded = const [],
  });

  final FeaturedItem? featured;
  final List<HomeItem> continueItems;
  final List<HomeItem> newChapters;
  final List<HomeItem> downloaded;

  /// Fictional sample entries for the home layout tests.
  static const HomeFeed preview = HomeFeed(
    featured: FeaturedItem(
      title: 'The Lantern Library',
      episodeLabel: 'Episode 12',
      meta: 'Season 2, episode 12 of 24',
      type: HomeContentType.anime,
      colors: [Color(0xFFFF9CCB), Color(0xFF7C5CFF)],
    ),
    continueItems: [
      HomeItem(
        title: 'Sakura Static',
        type: HomeContentType.manga,
        chapter: 'Chapter 18',
        colors: [Color(0xFFFF9CCB), Color(0xFFB8A6FF)],
        progress: 0.62,
      ),
      HomeItem(
        title: 'Coffee & Constellations',
        type: HomeContentType.novel,
        chapter: 'Chapter 7',
        colors: [Color(0xFFFFCFA3), Color(0xFFFF9CCB)],
        progress: 0.35,
      ),
      HomeItem(
        title: 'Neon Tide',
        type: HomeContentType.anime,
        chapter: 'Episode 4',
        colors: [Color(0xFF9BF0D0), Color(0xFFA9D8FF)],
        progress: 0.8,
      ),
      HomeItem(
        title: 'Paper Moons',
        type: HomeContentType.manga,
        chapter: 'Chapter 2',
        colors: [Color(0xFFB8A6FF), Color(0xFF7C5CFF)],
        progress: 0.15,
      ),
    ],
    newChapters: [
      HomeItem(
        title: 'Honeydew Days',
        type: HomeContentType.manga,
        chapter: 'Chapter 19',
        colors: [Color(0xFFFFB3A7), Color(0xFFFFCFA3)],
        badge: 'New',
      ),
      HomeItem(
        title: 'The Quiet Orchard',
        type: HomeContentType.novel,
        chapter: 'Chapter 8',
        colors: [Color(0xFF9BF0D0), Color(0xFF7C5CFF)],
        badge: 'New',
      ),
      HomeItem(
        title: 'Starfall Diner',
        type: HomeContentType.anime,
        chapter: 'Episode 5',
        colors: [Color(0xFFA9D8FF), Color(0xFFFF9CCB)],
        badge: 'New',
      ),
      HomeItem(
        title: 'Midnight Bookclub',
        type: HomeContentType.novel,
        chapter: 'Chapter 12',
        colors: [Color(0xFFB8A6FF), Color(0xFF5CA9F0)],
        badge: 'New',
      ),
    ],
    downloaded: [
      HomeItem(
        title: 'Rainy Day Radio',
        type: HomeContentType.manga,
        chapter: 'Chapter 6',
        colors: [Color(0xFFA9D8FF), Color(0xFF9BF0D0)],
        downloaded: true,
      ),
      HomeItem(
        title: 'The Last Teacup',
        type: HomeContentType.novel,
        chapter: 'Chapter 3',
        colors: [Color(0xFFFFCFA3), Color(0xFFFFB3A7)],
        downloaded: true,
      ),
    ],
  );
}

final homeFeedProvider = Provider<AsyncValue<HomeFeed>>((ref) {
  return ref.watch(libraryOverviewProvider).whenData((library) {
    HomeItem poster(
      LibraryItem item,
      Chapter chapter, {
      double? progress,
      String? badge,
    }) => HomeItem(
      title: item.entry.title,
      type: HomeContentType.values.byName(item.entry.type.name),
      chapter: chapter.title,
      chapterId: chapter.id,
      libraryId: item.id,
      coverUrl: item.entry.coverUrl,
      thumbnailUrl: chapter.thumbnailUrl,
      colors: contentPalette(item.entry.type, item.entry.title),
      progress: progress,
      badge: badge,
      downloaded: chapter.isDownloaded,
    );

    final sorted = [...library]
      ..sort((a, b) => b.activityAt.compareTo(a.activityAt));
    final recent = [
      for (final item in sorted)
        if (item.resumeChapter case final chapter? when item.isStarted)
          poster(
            item,
            chapter,
            progress: item.isCompleted ? null : item.progress,
          ),
    ];
    final latest = recent.firstOrNull;
    return HomeFeed(
      featured: latest == null
          ? null
          : FeaturedItem(
              title: latest.title,
              episodeLabel: latest.chapter,
              chapterId: latest.chapterId,
              coverUrl: latest.coverUrl,
              thumbnailUrl: latest.thumbnailUrl,
              meta: latest.type.label,
              type: latest.type,
              colors: latest.colors,
            ),
      continueItems: recent.take(12).toList(),
      newChapters: [
        for (final item in sorted)
          if (item.chapters.lastOrNull case final chapter? when item.hasUpdates)
            poster(item, chapter, badge: 'New'),
      ].take(12).toList(),
      downloaded: [
        for (final item in sorted)
          for (final chapter in item.chapters)
            if (chapter.isDownloaded) poster(item, chapter),
      ].take(12).toList(),
    );
  });
});
