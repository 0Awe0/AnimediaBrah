import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:animediabrah/core/theme/app_theme.dart';

double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final lighter = la > lb ? la : lb;
  final darker = la > lb ? lb : la;
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  group('color tokens meet AA contrast', () {
    final variants = <String, AnimediaColors>{
      'dark': AnimediaColors.dark(),
      'light': AnimediaColors.light(),
      'amoled': AnimediaColors.amoled(),
    };

    for (final entry in variants.entries) {
      final colors = entry.value;

      test('${entry.key}: primary text on background', () {
        expect(
          contrast(colors.textPrimary, colors.background),
          greaterThanOrEqualTo(4.5),
        );
      });

      test('${entry.key}: secondary text on background', () {
        expect(
          contrast(colors.textSecondary, colors.background),
          greaterThanOrEqualTo(4.5),
        );
      });

      test('${entry.key}: ink on primary fill', () {
        expect(
          contrast(colors.onPrimary, colors.primary),
          greaterThanOrEqualTo(4.5),
        );
      });

      test('${entry.key}: ink on secondary fill', () {
        expect(
          contrast(colors.onSecondary, colors.secondary),
          greaterThanOrEqualTo(4.5),
        );
      });

      test('${entry.key}: accent text on background', () {
        expect(
          contrast(colors.accentText, colors.background),
          greaterThanOrEqualTo(4.5),
        );
      });

      test('${entry.key}: success on background', () {
        expect(
          contrast(colors.success, colors.background),
          greaterThanOrEqualTo(4.5),
        );
      });

      test('${entry.key}: primary text on raised surface', () {
        expect(
          contrast(colors.textPrimary, colors.surfaceRaised),
          greaterThanOrEqualTo(4.5),
        );
      });

      test('${entry.key}: muted read text on muted surface', () {
        final blended = Color.alphaBlend(colors.textMuted, colors.surfaceMuted);
        expect(
          contrast(blended, colors.surfaceMuted),
          greaterThanOrEqualTo(4.5),
        );
      });
    }
  });

  test('theme exposes the design tokens as an extension', () {
    final theme = AppTheme.dark();
    final colors = theme.extension<AnimediaColors>();

    expect(colors, isNotNull);
    expect(colors!.primary, AppAccent.pink.darkSeed);
    expect(theme.textTheme.bodyMedium?.fontFamily, AppTypography.sans);
    expect(theme.colorScheme.brightness, Brightness.dark);
  });

  test('amoled variant uses a true black background', () {
    final theme = AppTheme.dark(amoled: true);
    expect(theme.scaffoldBackgroundColor, const Color(0xFF000000));
  });
}
