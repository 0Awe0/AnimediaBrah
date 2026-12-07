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
  });

  final AppThemeMode mode;
  final AppAccent accent;

  ThemePreferences copyWith({AppThemeMode? mode, AppAccent? accent}) {
    return ThemePreferences(
      mode: mode ?? this.mode,
      accent: accent ?? this.accent,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ThemePreferences &&
        other.mode == mode &&
        other.accent == accent;
  }

  @override
  int get hashCode => Object.hash(mode, accent);
}

/// App-wide appearance state. Persisted in phase 2 once the database lands.
final themePreferencesProvider =
    NotifierProvider<ThemeController, ThemePreferences>(ThemeController.new);

class ThemeController extends Notifier<ThemePreferences> {
  @override
  ThemePreferences build() => const ThemePreferences();

  void setMode(AppThemeMode mode) {
    state = state.copyWith(mode: mode);
  }

  void setAccent(AppAccent accent) {
    state = state.copyWith(accent: accent);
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
