import 'package:flutter/widgets.dart';

import '../theme/app_icons.dart';
import '../../domain/entities/content_type.dart';

/// Shared artwork helpers so every cover, row, and history card matches.
IconData contentIcon(ContentType type) {
  return switch (type) {
    ContentType.manga => AppIcons.image,
    ContentType.novel => AppIcons.bookOpen,
    ContentType.anime => AppIcons.television,
  };
}

/// Soft gradient art per content type, nudged by the title so neighbouring
/// covers do not look identical.
List<Color> contentPalette(ContentType type, String title) {
  final palettes = switch (type) {
    ContentType.manga => const [
      [Color(0xFFB23A7A), Color(0xFF6B3FA0)],
      [Color(0xFFA8448C), Color(0xFF4B4FA8)],
      [Color(0xFF8C3A9E), Color(0xFFB24A6B)],
    ],
    ContentType.novel => const [
      [Color(0xFF3F6BB2), Color(0xFF6B3FA0)],
      [Color(0xFF40699E), Color(0xFF9E4A8C)],
      [Color(0xFF4B4FA8), Color(0xFF3F8CB2)],
    ],
    ContentType.anime => const [
      [Color(0xFF8A3A9E), Color(0xFF3F4FA8)],
      [Color(0xFF6B3FA0), Color(0xFFB24A6B)],
      [Color(0xFF3F5BB2), Color(0xFF8C3A9E)],
    ],
  };

  return palettes[title.hashCode.abs() % palettes.length];
}
