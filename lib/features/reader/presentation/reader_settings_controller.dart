import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/storage/reader_settings_store.dart';
import '../../../domain/entities/reader_settings.dart';

final readerSettingsStoreProvider = Provider<ReaderSettingsStore>((ref) {
  return ReaderSettingsStore(
    file: profileFile(
      ref.watch(profileDirectoryProvider),
      'reader_settings.json',
    ),
  );
});

/// Reader preferences, loaded from disk and saved after short pauses.
class ReaderSettingsController extends Notifier<ReaderSettings> {
  late final ReaderSettingsStore _store;
  Timer? _saveTimer;
  bool _loaded = false;
  bool _touched = false;
  ReaderSettings _latest = const ReaderSettings();

  @override
  ReaderSettings build() {
    _store = ref.read(readerSettingsStoreProvider);
    Future.microtask(_load);
    ref.onDispose(() {
      _saveTimer?.cancel();
      _saveTimer = null;
      if (_loaded) {
        unawaited(_store.save(_latest));
      }
    });
    return const ReaderSettings();
  }

  Future<void> _load() async {
    final loaded = await _store.load();
    if (!_loaded && !_touched && ref.mounted) {
      _latest = loaded;
      state = loaded;
    }
    _loaded = true;
  }

  void _set(ReaderSettings next) {
    _touched = true;
    _latest = next;
    state = next;
    _scheduleSave();
  }

  void _scheduleSave() {
    if (!_loaded) {
      return;
    }
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 350), _flush);
  }

  void _flush() {
    _saveTimer?.cancel();
    _saveTimer = null;
    if (!_loaded) {
      return;
    }
    unawaited(_store.save(_latest));
  }

  void setMangaLayout(MangaLayout layout) {
    _set(state.copyWith(mangaLayout: layout));
  }

  void setDirection(ReadingDirection direction) {
    _set(state.copyWith(direction: direction));
  }

  void setFit(ReaderFit fit) {
    _set(state.copyWith(fit: fit));
  }

  void setBrightness(double brightness) {
    _set(state.copyWith(brightness: brightness.clamp(0.4, 1.0)));
  }

  void setNightPages(bool enabled) {
    _set(state.copyWith(nightPages: enabled));
  }

  void setDoubleTapZoom(bool enabled) {
    _set(state.copyWith(doubleTapZoom: enabled));
  }

  void setPreloadPages(bool enabled) {
    _set(state.copyWith(preloadPages: enabled));
  }

  void setTapZoneAction(TapZoneAction action) {
    _set(state.copyWith(tapZoneAction: action));
  }

  void setNovelTheme(NovelTheme theme) {
    _set(state.copyWith(novelTheme: theme));
  }

  void setNovelMode(NovelMode mode) {
    _set(state.copyWith(novelMode: mode));
  }

  void setNovelFontFamily(String family) {
    _set(state.copyWith(novelFontFamily: family));
  }

  void setNovelFontSize(double size) {
    _set(state.copyWith(novelFontSize: size.clamp(14, 28)));
  }

  void setNovelLineHeight(double height) {
    _set(state.copyWith(novelLineHeight: height.clamp(1.3, 2.2)));
  }

  void setNovelMargin(double margin) {
    _set(state.copyWith(novelMargin: margin.clamp(12, 48)));
  }

  void setChapterOrder(ChapterOrder order) {
    _set(state.copyWith(chapterOrder: order));
  }

  void reset() {
    _set(const ReaderSettings());
  }
}

final readerSettingsProvider =
    NotifierProvider<ReaderSettingsController, ReaderSettings>(
      ReaderSettingsController.new,
    );
