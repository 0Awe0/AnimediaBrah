import 'package:material_ui/material_ui.dart';

import 'reader_settings.dart';

/// Colors for the four novel reading themes.
@immutable
class NovelPalette {
  const NovelPalette({
    required this.background,
    required this.text,
    required this.muted,
    required this.surface,
    required this.isLight,
  });

  final Color background;
  final Color text;
  final Color muted;
  final Color surface;
  final bool isLight;
}

NovelPalette novelPalette(NovelTheme theme) {
  return switch (theme) {
    NovelTheme.softDark => const NovelPalette(
      background: Color(0xFF1A1625),
      text: Color(0xFFEDE7F6),
      muted: Color(0xFFB6AEC8),
      surface: Color(0xFF261F36),
      isLight: false,
    ),
    NovelTheme.sepia => const NovelPalette(
      background: Color(0xFFF4E8D0),
      text: Color(0xFF3B2F22),
      muted: Color(0xFF7A6A55),
      surface: Color(0xFFEBDBC0),
      isLight: true,
    ),
    NovelTheme.light => const NovelPalette(
      background: Color(0xFFFBF7FF),
      text: Color(0xFF241C33),
      muted: Color(0xFF6B6280),
      surface: Color(0xFFF1EAF8),
      isLight: true,
    ),
    NovelTheme.amoled => const NovelPalette(
      background: Color(0xFF000000),
      text: Color(0xFFE9E2F5),
      muted: Color(0xFF9B93AB),
      surface: Color(0xFF141414),
      isLight: false,
    ),
  };
}
