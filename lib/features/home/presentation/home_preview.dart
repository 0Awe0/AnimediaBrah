import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_icons.dart';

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
  });

  final String title;
  final HomeContentType type;
  final String chapter;
  final List<Color> colors;
  final double? progress;
  final String? badge;
  final bool downloaded;
}

class FeaturedItem {
  const FeaturedItem({
    required this.title,
    required this.episodeLabel,
    required this.meta,
    required this.type,
    required this.colors,
  });

  final String title;
  final String episodeLabel;
  final String meta;
  final HomeContentType type;
  final List<Color> colors;
}

class HomeFeed {
  const HomeFeed({
    required this.featured,
    required this.continueItems,
    required this.newChapters,
    required this.downloaded,
  });

  final FeaturedItem featured;
  final List<HomeItem> continueItems;
  final List<HomeItem> newChapters;
  final List<HomeItem> downloaded;

  /// Fictional sample entries so the phase 1 layout has something to hold.
  /// Replaced by the local library in phase 2/4.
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

/// Swapped for a database-backed feed once the library exists.
final homeFeedProvider = Provider<HomeFeed>((ref) => HomeFeed.preview);
