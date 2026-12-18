/// Central design system for AnimediaBrah.
///
/// Everything visual starts here: raw palette tokens, shape and spacing
/// constants, typography, and the [ThemeData] builders for the dark, light,
/// and AMOLED variants. Widgets must read colors from [AnimediaColors] (via
/// `context.colors`) and shapes from [AppRadii] instead of hardcoding values.
library;

import 'package:material_ui/material_ui.dart';

/// The selectable accent palette. Pink is the default.
enum AppAccent {
  pink(
    label: 'Pink',
    darkSeed: Color(0xFFFF9CCB),
    lightSeed: Color(0xFFF06CA8),
    lightText: Color(0xFFB23670),
  ),
  lilac(
    label: 'Lilac',
    darkSeed: Color(0xFFB8A6FF),
    lightSeed: Color(0xFF7C63F2),
    lightText: Color(0xFF5B44C4),
  ),
  mint(
    label: 'Mint',
    darkSeed: Color(0xFF9BF0D0),
    lightSeed: Color(0xFF34C79B),
    lightText: Color(0xFF1E7A5C),
  ),
  coral(
    label: 'Coral',
    darkSeed: Color(0xFFFFB3A7),
    lightSeed: Color(0xFFF07C6C),
    lightText: Color(0xFFB23A2D),
  ),
  peach(
    label: 'Peach',
    darkSeed: Color(0xFFFFCFA3),
    lightSeed: Color(0xFFF0A15C),
    lightText: Color(0xFFA85E1F),
  ),
  sky(
    label: 'Sky',
    darkSeed: Color(0xFFA9D8FF),
    lightSeed: Color(0xFF5CA9F0),
    lightText: Color(0xFF1F6AA8),
  );

  const AppAccent({
    required this.label,
    required this.darkSeed,
    required this.lightSeed,
    required this.lightText,
  });

  final String label;
  final Color darkSeed;
  final Color lightSeed;

  /// Accent that is safe to use as text/icon color on the light background.
  final Color lightText;
}

/// Semantic color tokens, adapted per theme brightness.
///
/// Use `context.colors` rather than `Theme.of(context).colorScheme` for
/// app-specific tokens such as [surfaceRaised] or [readerPage].
@immutable
class AnimediaColors extends ThemeExtension<AnimediaColors> {
  const AnimediaColors({
    required this.background,
    required this.surface,
    required this.surfaceRaised,
    required this.surfaceMuted,
    required this.primary,
    required this.onPrimary,
    required this.accentText,
    required this.secondary,
    required this.onSecondary,
    required this.success,
    required this.textPrimary,
    required this.textSecondary,
    required this.readerPage,
    required this.outline,
    required this.error,
    required this.onError,
    required this.scrim,
  });

  factory AnimediaColors.dark({AppAccent accent = AppAccent.pink}) {
    return AnimediaColors(
      background: const Color(0xFF15111F),
      surface: const Color(0xFF241C36),
      surfaceRaised: const Color(0xFF3B2A66),
      surfaceMuted: const Color(0xFF2A2040),
      primary: accent.darkSeed,
      onPrimary: _readableOn(accent.darkSeed),
      accentText: accent.darkSeed,
      secondary: const Color(0xFFB8A6FF),
      onSecondary: const Color(0xFF241552),
      success: const Color(0xFF9BF0D0),
      textPrimary: const Color(0xFFF4EEFF),
      textSecondary: const Color(0xFFB9AED6),
      readerPage: const Color(0xFFEFE9FA),
      outline: const Color(0xFF5A4A7E),
      error: const Color(0xFFFF8FA3),
      onError: const Color(0xFF3A0B14),
      scrim: const Color(0xCC0B0712),
    );
  }

  factory AnimediaColors.amoled({AppAccent accent = AppAccent.pink}) {
    return AnimediaColors.dark(accent: accent).copyWith(
      background: const Color(0xFF000000),
      surface: const Color(0xFF0F0B18),
      surfaceRaised: const Color(0xFF1E1730),
      surfaceMuted: const Color(0xFF120E1D),
      outline: const Color(0xFF3A2E54),
      scrim: const Color(0xE6000000),
    );
  }

  factory AnimediaColors.light({AppAccent accent = AppAccent.pink}) {
    return AnimediaColors(
      background: const Color(0xFFF6F1FF),
      surface: const Color(0xFFFFFFFF),
      surfaceRaised: const Color(0xFFEDE3FF),
      surfaceMuted: const Color(0xFFE4DAF5),
      primary: accent.lightSeed,
      onPrimary: _readableOn(accent.lightSeed),
      accentText: accent.lightText,
      secondary: const Color(0xFFB8A6FF),
      onSecondary: const Color(0xFF241552),
      success: const Color(0xFF1E7A5C),
      textPrimary: const Color(0xFF241C36),
      textSecondary: const Color(0xFF6B5C86),
      readerPage: const Color(0xFFFBF7FF),
      outline: const Color(0xFFD6C9EC),
      error: const Color(0xFFC63B57),
      onError: const Color(0xFFFFFFFF),
      scrim: const Color(0x66140D22),
    );
  }

  final Color background;
  final Color surface;
  final Color surfaceRaised;
  final Color surfaceMuted;
  final Color primary;
  final Color onPrimary;

  /// Accent that is readable as text or an icon on [background].
  final Color accentText;
  final Color secondary;
  final Color onSecondary;
  final Color success;
  final Color textPrimary;
  final Color textSecondary;

  /// Paper color for manga and novel pages.
  final Color readerPage;
  final Color outline;
  final Color error;
  final Color onError;
  final Color scrim;

  /// Softened primary ink that stays readable on [surfaceMuted], used for
  /// already-read rows.
  Color get textMuted => textPrimary.withValues(alpha: 0.82);

  @override
  AnimediaColors copyWith({
    Color? background,
    Color? surface,
    Color? surfaceRaised,
    Color? surfaceMuted,
    Color? primary,
    Color? onPrimary,
    Color? accentText,
    Color? secondary,
    Color? onSecondary,
    Color? success,
    Color? textPrimary,
    Color? textSecondary,
    Color? readerPage,
    Color? outline,
    Color? error,
    Color? onError,
    Color? scrim,
  }) {
    return AnimediaColors(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceRaised: surfaceRaised ?? this.surfaceRaised,
      surfaceMuted: surfaceMuted ?? this.surfaceMuted,
      primary: primary ?? this.primary,
      onPrimary: onPrimary ?? this.onPrimary,
      accentText: accentText ?? this.accentText,
      secondary: secondary ?? this.secondary,
      onSecondary: onSecondary ?? this.onSecondary,
      success: success ?? this.success,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      readerPage: readerPage ?? this.readerPage,
      outline: outline ?? this.outline,
      error: error ?? this.error,
      onError: onError ?? this.onError,
      scrim: scrim ?? this.scrim,
    );
  }

  @override
  AnimediaColors lerp(AnimediaColors? other, double t) {
    if (other == null) {
      return this;
    }
    return AnimediaColors(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceRaised: Color.lerp(surfaceRaised, other.surfaceRaised, t)!,
      surfaceMuted: Color.lerp(surfaceMuted, other.surfaceMuted, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      accentText: Color.lerp(accentText, other.accentText, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      onSecondary: Color.lerp(onSecondary, other.onSecondary, t)!,
      success: Color.lerp(success, other.success, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      readerPage: Color.lerp(readerPage, other.readerPage, t)!,
      outline: Color.lerp(outline, other.outline, t)!,
      error: Color.lerp(error, other.error, t)!,
      onError: Color.lerp(onError, other.onError, t)!,
      scrim: Color.lerp(scrim, other.scrim, t)!,
    );
  }

  /// Picks the ink or white foreground with the higher contrast ratio.
  static Color _readableOn(Color fill) {
    const ink = Color(0xFF241C36);
    const white = Color(0xFFFFFFFF);
    return _contrastRatio(fill, ink) >= _contrastRatio(fill, white)
        ? ink
        : white;
  }

  static double _contrastRatio(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    final lighter = la > lb ? la : lb;
    final darker = la > lb ? lb : la;
    return (lighter + 0.05) / (darker + 0.05);
  }
}

/// Corner radii. Rounded, never sharp.
abstract final class AppRadii {
  static const double thumb = 12;
  static const double cover = 16;
  static const double card = 18;
  static const double hero = 20;
  static const double page = 18;
  static const double sheet = 24;
  static const double pill = 999;

  static const BorderRadius thumbRadius = BorderRadius.all(
    Radius.circular(thumb),
  );
  static const BorderRadius coverRadius = BorderRadius.all(
    Radius.circular(cover),
  );
  static const BorderRadius cardRadius = BorderRadius.all(
    Radius.circular(card),
  );
  static const BorderRadius heroRadius = BorderRadius.all(
    Radius.circular(hero),
  );
  static const BorderRadius pageRadius = BorderRadius.all(
    Radius.circular(page),
  );
  static const BorderRadius sheetRadius = BorderRadius.vertical(
    top: Radius.circular(sheet),
  );
  static const BorderRadius pillRadius = BorderRadius.all(
    Radius.circular(pill),
  );
}

/// Spacing scale, in logical pixels.
abstract final class AppSpacing {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;
  static const double huge = 40;
}

/// Motion tokens. Durations are short and bouncy; motion is disabled by the
/// platform's "reduce motion" setting wherever [AppMotion.curve] is used.
abstract final class AppMotion {
  static const Duration quick = Duration(milliseconds: 150);
  static const Duration standard = Duration(milliseconds: 220);
  static const Duration gentle = Duration(milliseconds: 300);
  static const Duration splash = Duration(milliseconds: 900);

  static const Curve curve = Curves.easeOutBack;
  static const Curve softCurve = Curves.easeOutCubic;
}

/// Typography tokens. Nunito for UI, Merriweather for the optional novel serif.
abstract final class AppTypography {
  static const String sans = 'Nunito';
  static const String serif = 'Merriweather';

  static const TextStyle wordmark = TextStyle(
    fontFamily: sans,
    fontSize: 26,
    height: 1.05,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.6,
  );

  /// Reader body defaults; the novel settings screen tweaks a copy of this.
  static const TextStyle serifBody = TextStyle(
    fontFamily: serif,
    fontSize: 18,
    height: 1.7,
    fontWeight: FontWeight.w400,
  );

  static TextTheme textTheme(Color primary, Color secondary) {
    TextStyle base(TextStyle style) => style.copyWith(fontFamily: sans);

    return TextTheme(
      displayLarge: base(
        TextStyle(
          fontSize: 40,
          height: 1.1,
          fontWeight: FontWeight.w700,
          letterSpacing: -1,
          color: primary,
        ),
      ),
      displayMedium: base(
        TextStyle(
          fontSize: 34,
          height: 1.15,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.8,
          color: primary,
        ),
      ),
      displaySmall: base(
        TextStyle(
          fontSize: 30,
          height: 1.2,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
          color: primary,
        ),
      ),
      headlineLarge: base(
        TextStyle(
          fontSize: 28,
          height: 1.2,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.4,
          color: primary,
        ),
      ),
      headlineMedium: base(
        TextStyle(
          fontSize: 24,
          height: 1.25,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.3,
          color: primary,
        ),
      ),
      headlineSmall: base(
        TextStyle(
          fontSize: 20,
          height: 1.3,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
          color: primary,
        ),
      ),
      titleLarge: base(
        TextStyle(
          fontSize: 19,
          height: 1.3,
          fontWeight: FontWeight.w600,
          color: primary,
        ),
      ),
      titleMedium: base(
        TextStyle(
          fontSize: 16,
          height: 1.35,
          fontWeight: FontWeight.w500,
          color: primary,
        ),
      ),
      titleSmall: base(
        TextStyle(
          fontSize: 14,
          height: 1.35,
          fontWeight: FontWeight.w600,
          color: primary,
        ),
      ),
      bodyLarge: base(
        TextStyle(
          fontSize: 16,
          height: 1.55,
          fontWeight: FontWeight.w400,
          color: primary,
        ),
      ),
      bodyMedium: base(
        TextStyle(
          fontSize: 14,
          height: 1.55,
          fontWeight: FontWeight.w400,
          color: primary,
        ),
      ),
      bodySmall: base(
        TextStyle(
          fontSize: 12.5,
          height: 1.5,
          fontWeight: FontWeight.w400,
          color: secondary,
        ),
      ),
      labelLarge: base(
        TextStyle(
          fontSize: 15,
          height: 1.2,
          fontWeight: FontWeight.w600,
          color: primary,
        ),
      ),
      labelMedium: base(
        TextStyle(
          fontSize: 13,
          height: 1.2,
          fontWeight: FontWeight.w500,
          color: primary,
        ),
      ),
      labelSmall: base(
        TextStyle(
          fontSize: 11,
          height: 1.2,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
          color: secondary,
        ),
      ),
    );
  }
}

/// Builds the three theme variants from the shared tokens.
abstract final class AppTheme {
  static ThemeData dark({
    AppAccent accent = AppAccent.pink,
    bool amoled = false,
  }) {
    final colors = amoled
        ? AnimediaColors.amoled(accent: accent)
        : AnimediaColors.dark(accent: accent);
    return _build(colors, Brightness.dark);
  }

  static ThemeData light({AppAccent accent = AppAccent.pink}) {
    return _build(AnimediaColors.light(accent: accent), Brightness.light);
  }

  static ThemeData _build(AnimediaColors colors, Brightness brightness) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: colors.primary,
      onPrimary: colors.onPrimary,
      secondary: colors.secondary,
      onSecondary: colors.onSecondary,
      error: colors.error,
      onError: colors.onError,
      surface: colors.surface,
      onSurface: colors.textPrimary,
      surfaceContainerHighest: colors.surfaceMuted,
      onSurfaceVariant: colors.textSecondary,
      outline: colors.outline,
      outlineVariant: colors.surfaceRaised,
      shadow: const Color(0xFF000000),
      scrim: colors.scrim,
      inverseSurface: colors.textPrimary,
      onInverseSurface: colors.background,
      inversePrimary: colors.accentText,
    );

    final textTheme = AppTypography.textTheme(
      colors.textPrimary,
      colors.textSecondary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: colors.background,
      canvasColor: colors.background,
      fontFamily: AppTypography.sans,
      textTheme: textTheme,
      extensions: <ThemeExtension<dynamic>>[colors],
      iconTheme: IconThemeData(color: colors.textPrimary, size: 22),
      primaryIconTheme: IconThemeData(color: colors.textPrimary, size: 22),
      splashColor: colors.primary.withValues(alpha: 0.12),
      highlightColor: colors.primary.withValues(alpha: 0.08),
      hoverColor: colors.surfaceRaised.withValues(alpha: 0.7),
      focusColor: colors.primary.withValues(alpha: 0.18),
      dividerTheme: DividerThemeData(
        color: colors.surfaceMuted,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: colors.textPrimary, size: 22),
        titleTextStyle: textTheme.titleLarge,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStatePropertyAll(colors.primary),
          foregroundColor: WidgetStatePropertyAll(colors.onPrimary),
          overlayColor: WidgetStatePropertyAll(
            colors.onPrimary.withValues(alpha: 0.08),
          ),
          elevation: const WidgetStatePropertyAll(0),
          minimumSize: const WidgetStatePropertyAll(Size(0, 48)),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 22, vertical: 12),
          ),
          shape: const WidgetStatePropertyAll(StadiumBorder()),
          textStyle: WidgetStatePropertyAll(
            textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStatePropertyAll(colors.textPrimary),
          overlayColor: WidgetStatePropertyAll(
            colors.primary.withValues(alpha: 0.1),
          ),
          shape: const WidgetStatePropertyAll(StadiumBorder()),
          textStyle: WidgetStatePropertyAll(textTheme.labelLarge),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStatePropertyAll(colors.textPrimary),
          overlayColor: WidgetStatePropertyAll(
            colors.primary.withValues(alpha: 0.12),
          ),
          shape: const WidgetStatePropertyAll(CircleBorder()),
        ),
      ),
      cardTheme: CardThemeData(
        color: colors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.cardRadius),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: colors.surface,
        selectedColor: colors.secondary,
        disabledColor: colors.surfaceMuted,
        surfaceTintColor: Colors.transparent,
        side: BorderSide.none,
        shape: const StadiumBorder(),
        showCheckmark: false,
        elevation: 0,
        pressElevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        labelStyle: textTheme.labelMedium!,
        secondaryLabelStyle: textTheme.labelMedium!.copyWith(
          color: colors.onSecondary,
          fontWeight: FontWeight.w600,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surface,
        hintStyle: textTheme.bodyMedium?.copyWith(color: colors.textSecondary),
        prefixIconColor: colors.textSecondary,
        suffixIconColor: colors.textSecondary,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 14,
        ),
        border: const OutlineInputBorder(
          borderRadius: AppRadii.pillRadius,
          borderSide: BorderSide.none,
        ),
        enabledBorder: const OutlineInputBorder(
          borderRadius: AppRadii.pillRadius,
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppRadii.pillRadius,
          borderSide: BorderSide(color: colors.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: AppRadii.pillRadius,
          borderSide: BorderSide(color: colors.error, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: AppRadii.pillRadius,
          borderSide: BorderSide(color: colors.error, width: 1.5),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: colors.surfaceRaised,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: colors.textPrimary,
        ),
        actionTextColor: colors.accentText,
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.cardRadius),
        insetPadding: const EdgeInsets.all(AppSpacing.md),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.cardRadius),
        titleTextStyle: textTheme.headlineSmall,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: colors.textSecondary,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.surface,
        modalBackgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.sheetRadius),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: colors.surfaceRaised,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.cardRadius),
        textStyle: textTheme.bodyMedium,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: colors.primary,
        linearTrackColor: colors.surfaceMuted,
        circularTrackColor: colors.surfaceMuted,
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: colors.primary,
        inactiveTrackColor: colors.surfaceMuted,
        thumbColor: colors.primary,
        overlayColor: colors.primary.withValues(alpha: 0.16),
        trackHeight: 4,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? colors.onPrimary
              : colors.textSecondary,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? colors.primary
              : colors.surfaceMuted,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: colors.textSecondary,
        textColor: colors.textPrimary,
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.cardRadius),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: colors.primary,
        selectionColor: colors.primary.withValues(alpha: 0.28),
        selectionHandleColor: colors.primary,
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStatePropertyAll(
          colors.textSecondary.withValues(alpha: 0.5),
        ),
        radius: const Radius.circular(AppRadii.pill),
        thickness: const WidgetStatePropertyAll(6),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: colors.surfaceRaised,
          borderRadius: AppRadii.thumbRadius,
        ),
        textStyle: textTheme.bodySmall?.copyWith(color: colors.textPrimary),
      ),
    );
  }
}

/// Ergonomic token access: `context.colors.primary`, `context.textTheme`, etc.
extension AnimediaThemeContext on BuildContext {
  AnimediaColors get colors =>
      Theme.of(this).extension<AnimediaColors>() ?? AnimediaColors.dark();

  TextTheme get textTheme => Theme.of(this).textTheme;

  bool get isDark => Theme.of(this).brightness == Brightness.dark;

  bool get reduceMotion => MediaQuery.maybeDisableAnimationsOf(this) ?? false;
}
