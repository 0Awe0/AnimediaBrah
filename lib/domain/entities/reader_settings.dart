import 'package:material_ui/material_ui.dart';

/// How manga pages are laid out.
enum MangaLayout {
  vertical('Webtoon'),
  single('Single page'),
  double('Double page');

  const MangaLayout(this.label);

  final String label;
}

/// Page-turn direction for paged reader modes.
enum ReadingDirection {
  leftToRight('Left to right'),
  rightToLeft('Right to left');

  const ReadingDirection(this.label);

  final String label;
}

/// How a page fills the viewport.
enum ReaderFit {
  width('Fit width'),
  height('Fit height');

  const ReaderFit(this.label);

  final String label;
}

/// What a side tap does in the reader.
enum TapZoneAction {
  turnPage('Turn pages'),
  toggleControls('Show controls');

  const TapZoneAction(this.label);

  final String label;
}

/// Reader page themes.
enum NovelTheme {
  softDark('Soft dark'),
  sepia('Sepia'),
  light('Light'),
  amoled('AMOLED');

  const NovelTheme(this.label);

  final String label;
}

/// Display order for chapter and episode lists.
///
/// Lists stay chronological for navigation; this only changes how they are
/// displayed, keeping the true episode numbers.
enum ChapterOrder {
  latestFirst('Latest first'),
  oldestFirst('Oldest first');

  const ChapterOrder(this.label);

  final String label;

  ChapterOrder get toggled => switch (this) {
    latestFirst => oldestFirst,
    oldestFirst => latestFirst,
  };

  /// Canonical list indices in display order.
  List<int> displayIndices(int length) => switch (this) {
    latestFirst => [for (var i = length - 1; i >= 0; i--) i],
    oldestFirst => [for (var i = 0; i < length; i++) i],
  };
}

/// Novel reading flow.
enum NovelMode {
  scroll('Scroll'),
  paged('Pages');

  const NovelMode(this.label);

  final String label;
}

/// Reader preferences shared by the manga, novel, and player screens.
///
/// Values are intentionally plain so they can be serialized to a small JSON
/// settings file without a schema migration.
@immutable
class ReaderSettings {
  const ReaderSettings({
    this.mangaLayout = MangaLayout.vertical,
    this.direction = ReadingDirection.leftToRight,
    this.fit = ReaderFit.width,
    this.brightness = 1,
    this.nightPages = false,
    this.doubleTapZoom = true,
    this.preloadPages = true,
    this.tapZoneAction = TapZoneAction.turnPage,
    this.novelTheme = NovelTheme.softDark,
    this.novelMode = NovelMode.scroll,
    this.novelFontFamily = 'Nunito',
    this.novelFontSize = 18,
    this.novelLineHeight = 1.7,
    this.novelMargin = 24,
    this.chapterOrder = ChapterOrder.latestFirst,
  });

  final MangaLayout mangaLayout;
  final ReadingDirection direction;
  final ReaderFit fit;

  /// 0.4 to 1.0. The reader dims the page rather than changing the system
  /// brightness, which works the same on Windows and Android.
  final double brightness;
  final bool nightPages;
  final bool doubleTapZoom;
  final bool preloadPages;
  final TapZoneAction tapZoneAction;

  final NovelTheme novelTheme;
  final NovelMode novelMode;
  final String novelFontFamily;
  final double novelFontSize;
  final double novelLineHeight;
  final double novelMargin;

  /// Latest chapters first by default; remembered per profile.
  final ChapterOrder chapterOrder;

  bool get isSerif => novelFontFamily == 'Merriweather';

  ReaderSettings copyWith({
    MangaLayout? mangaLayout,
    ReadingDirection? direction,
    ReaderFit? fit,
    double? brightness,
    bool? nightPages,
    bool? doubleTapZoom,
    bool? preloadPages,
    TapZoneAction? tapZoneAction,
    NovelTheme? novelTheme,
    NovelMode? novelMode,
    String? novelFontFamily,
    double? novelFontSize,
    double? novelLineHeight,
    double? novelMargin,
    ChapterOrder? chapterOrder,
  }) {
    return ReaderSettings(
      mangaLayout: mangaLayout ?? this.mangaLayout,
      direction: direction ?? this.direction,
      fit: fit ?? this.fit,
      brightness: brightness ?? this.brightness,
      nightPages: nightPages ?? this.nightPages,
      doubleTapZoom: doubleTapZoom ?? this.doubleTapZoom,
      preloadPages: preloadPages ?? this.preloadPages,
      tapZoneAction: tapZoneAction ?? this.tapZoneAction,
      novelTheme: novelTheme ?? this.novelTheme,
      novelMode: novelMode ?? this.novelMode,
      novelFontFamily: novelFontFamily ?? this.novelFontFamily,
      novelFontSize: novelFontSize ?? this.novelFontSize,
      novelLineHeight: novelLineHeight ?? this.novelLineHeight,
      novelMargin: novelMargin ?? this.novelMargin,
      chapterOrder: chapterOrder ?? this.chapterOrder,
    );
  }
}
