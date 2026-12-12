import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';

/// How the app resolves brightness, including the AMOLED variant.
enum AppThemeMode {
  system('System'),
  dark('Soft dark'),
  light('Light'),
  amoled('AMOLED');

  const AppThemeMode(this.label);

  final String label;
}

@immutable
class ThemePreferences {
  const ThemePreferences({
    this.mode = AppThemeMode.dark,
    this.accent = AppAccent.pink,
    this.reduceMotion = false,
    this.showAdultContent = false,
  });

  final AppThemeMode mode;
  final AppAccent accent;
  final bool reduceMotion;
  final bool showAdultContent;

  ThemePreferences copyWith({
    AppThemeMode? mode,
    AppAccent? accent,
    bool? reduceMotion,
    bool? showAdultContent,
  }) {
    return ThemePreferences(
      mode: mode ?? this.mode,
      accent: accent ?? this.accent,
      reduceMotion: reduceMotion ?? this.reduceMotion,
      showAdultContent: showAdultContent ?? this.showAdultContent,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ThemePreferences &&
        other.mode == mode &&
        other.accent == accent &&
        other.reduceMotion == reduceMotion &&
        other.showAdultContent == showAdultContent;
  }

  @override
  int get hashCode => Object.hash(mode, accent, reduceMotion, showAdultContent);

  static Future<ThemePreferences> load(File file) async {
    try {
      final data =
          jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      return ThemePreferences(
        mode:
            AppThemeMode.values
                .where((mode) => mode.name == data['mode'])
                .firstOrNull ??
            AppThemeMode.dark,
        accent:
            AppAccent.values
                .where((accent) => accent.name == data['accent'])
                .firstOrNull ??
            AppAccent.pink,
        reduceMotion: data['reduceMotion'] == true,
        showAdultContent: data['showAdultContent'] == true,
      );
    } on Object {
      return const ThemePreferences();
    }
  }

  Future<void> save(File file) async {
    await file.parent.create(recursive: true);
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(
      jsonEncode({
        'mode': mode.name,
        'accent': accent.name,
        'reduceMotion': reduceMotion,
        'showAdultContent': showAdultContent,
      }),
      flush: true,
    );
    await temp.rename(file.path);
  }
}

final initialThemePreferencesProvider = Provider<ThemePreferences>(
  (ref) => const ThemePreferences(),
);
final themePreferencesFileProvider = Provider<File?>((ref) => null);
final showAdultContentProvider = Provider<bool>(
  (ref) => ref.watch(
    themePreferencesProvider.select((value) => value.showAdultContent),
  ),
);

final themePreferencesProvider =
    NotifierProvider<ThemeController, ThemePreferences>(ThemeController.new);

class ThemeController extends Notifier<ThemePreferences> {
  Future<void> _write = Future.value();

  @override
  ThemePreferences build() => ref.watch(initialThemePreferencesProvider);

  Future<void> setMode(AppThemeMode mode) => _apply(state.copyWith(mode: mode));

  Future<void> setAccent(AppAccent accent) =>
      _apply(state.copyWith(accent: accent));

  Future<void> setReduceMotion(bool enabled) =>
      _apply(state.copyWith(reduceMotion: enabled));

  Future<void> setShowAdultContent(bool enabled) =>
      _apply(state.copyWith(showAdultContent: enabled));

  Future<void> _apply(ThemePreferences next) async {
    final previous = state;
    final file = ref.read(themePreferencesFileProvider);
    state = next;
    if (file == null) return;
    final pending = _write.then((_) => next.save(file));
    _write = pending.then<void>((_) {}, onError: (Object _) {});
    try {
      await pending;
    } on Object {
      if (ref.mounted && state == next) state = previous;
      rethrow;
    }
  }
}

/// Convenience for the root widget.
ThemeMode themeModeFor(AppThemeMode mode) {
  return switch (mode) {
    AppThemeMode.system => ThemeMode.system,
    AppThemeMode.dark || AppThemeMode.amoled => ThemeMode.dark,
    AppThemeMode.light => ThemeMode.light,
  };
}
