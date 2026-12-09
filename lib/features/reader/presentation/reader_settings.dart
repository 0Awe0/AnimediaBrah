import 'package:flutter_riverpod/flutter_riverpod.dart';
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

/// Novel page themes.
enum NovelTheme {
  softDark('Soft dark'),
  sepia('Sepia'),
  light('Light'),
  amoled('AMOLED');

  const NovelTheme(this.label);

  final String label;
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
/// settings file later without a schema migration.
@immutable
class ReaderSettings {
  const ReaderSettings({
    this.mangaLayout = MangaLayout.vertical,
    this.direction = ReadingDirection.leftToRight,
    this.fit = ReaderFit.width,
    this.brightness = 1,
    this.nightPages = false,
    this.doubleTapZoom = true,
    this.tapZoneAction = TapZoneAction.turnPage,
    this.novelTheme = NovelTheme.softDark,
    this.novelMode = NovelMode.scroll,
    this.novelFontFamily = 'Nunito',
    this.novelFontSize = 18,
    this.novelLineHeight = 1.7,
    this.novelMargin = 24,
  });

  final MangaLayout mangaLayout;
  final ReadingDirection direction;
  final ReaderFit fit;

  /// 0.4 to 1.0. The reader dims the page rather than changing the system
  /// brightness, which works the same on Windows and Android.
  final double brightness;
  final bool nightPages;
  final bool doubleTapZoom;
  final TapZoneAction tapZoneAction;

  final NovelTheme novelTheme;
  final NovelMode novelMode;
  final String novelFontFamily;
  final double novelFontSize;
  final double novelLineHeight;
  final double novelMargin;

  bool get isSerif => novelFontFamily == 'Merriweather';

  ReaderSettings copyWith({
    MangaLayout? mangaLayout,
    ReadingDirection? direction,
    ReaderFit? fit,
    double? brightness,
    bool? nightPages,
    bool? doubleTapZoom,
    TapZoneAction? tapZoneAction,
    NovelTheme? novelTheme,
    NovelMode? novelMode,
    String? novelFontFamily,
    double? novelFontSize,
    double? novelLineHeight,
    double? novelMargin,
  }) {
    return ReaderSettings(
      mangaLayout: mangaLayout ?? this.mangaLayout,
      direction: direction ?? this.direction,
      fit: fit ?? this.fit,
      brightness: brightness ?? this.brightness,
      nightPages: nightPages ?? this.nightPages,
      doubleTapZoom: doubleTapZoom ?? this.doubleTapZoom,
      tapZoneAction: tapZoneAction ?? this.tapZoneAction,
      novelTheme: novelTheme ?? this.novelTheme,
      novelMode: novelMode ?? this.novelMode,
      novelFontFamily: novelFontFamily ?? this.novelFontFamily,
      novelFontSize: novelFontSize ?? this.novelFontSize,
      novelLineHeight: novelLineHeight ?? this.novelLineHeight,
      novelMargin: novelMargin ?? this.novelMargin,
    );
  }
}

/// In-memory reader preferences. Persistence lands in the settings step.
class ReaderSettingsController extends Notifier<ReaderSettings> {
  @override
  ReaderSettings build() => const ReaderSettings();

  void setMangaLayout(MangaLayout layout) {
    state = state.copyWith(mangaLayout: layout);
  }

  void setDirection(ReadingDirection direction) {
    state = state.copyWith(direction: direction);
  }

  void setFit(ReaderFit fit) {
    state = state.copyWith(fit: fit);
  }

  void setBrightness(double brightness) {
    state = state.copyWith(brightness: brightness.clamp(0.4, 1.0));
  }

  void setNightPages(bool enabled) {
    state = state.copyWith(nightPages: enabled);
  }

  void setDoubleTapZoom(bool enabled) {
    state = state.copyWith(doubleTapZoom: enabled);
  }

  void setTapZoneAction(TapZoneAction action) {
    state = state.copyWith(tapZoneAction: action);
  }

  void setNovelTheme(NovelTheme theme) {
    state = state.copyWith(novelTheme: theme);
  }

  void setNovelMode(NovelMode mode) {
    state = state.copyWith(novelMode: mode);
  }

  void setNovelFontFamily(String family) {
    state = state.copyWith(novelFontFamily: family);
  }

  void setNovelFontSize(double size) {
    state = state.copyWith(novelFontSize: size.clamp(14, 28));
  }

  void setNovelLineHeight(double height) {
    state = state.copyWith(novelLineHeight: height.clamp(1.3, 2.2));
  }

  void setNovelMargin(double margin) {
    state = state.copyWith(novelMargin: margin.clamp(12, 48));
  }
}

final readerSettingsProvider =
    NotifierProvider<ReaderSettingsController, ReaderSettings>(
      ReaderSettingsController.new,
    );
