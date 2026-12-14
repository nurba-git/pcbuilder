import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

import '../utils/constants.dart';

/// Spacing scale (4-point grid). Use these instead of raw numbers.
class Insets {
  Insets._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double x3 = 32;
  static const double x4 = 40;

  /// Horizontal padding of every screen.
  static const double screen = 16;
}

/// Corner radii.
class Radii {
  Radii._();

  static const double sm = 8; // chips, thumbnails, small elements
  static const double md = 10; // buttons, inputs
  static const double card = 12; // product cards, panels
  static const double sheet = 20; // bottom sheets
}

/// Motion: short and functional (150–250 ms).
class Motion {
  Motion._();

  static const Duration fast = Duration(milliseconds: 150);
  static const Duration normal = Duration(milliseconds: 200);
  static const Duration slow = Duration(milliseconds: 250);
  static const Curve curve = Curves.easeOutCubic;
}

/// Design tokens that Material's ColorScheme has no slot for.
@immutable
class AppTokens extends ThemeExtension<AppTokens> {
  const AppTokens({
    required this.border,
    required this.surfaceAlt,
    required this.textSecondary,
    required this.success,
    required this.warning,
    required this.error,
  });

  final Color border;
  final Color surfaceAlt;
  final Color textSecondary;
  final Color success;
  final Color warning;
  final Color error;

  static const light = AppTokens(
    border: AppColors.lightBorder,
    surfaceAlt: AppColors.lightSurfaceAlt,
    textSecondary: AppColors.lightTextSecondary,
    success: AppColors.success,
    warning: AppColors.warning,
    error: AppColors.error,
  );

  // Slightly lighter semantic tones keep 4.5:1 contrast on dark surfaces.
  static const dark = AppTokens(
    border: AppColors.darkBorder,
    surfaceAlt: AppColors.darkSurfaceAlt,
    textSecondary: AppColors.darkTextSecondary,
    success: Color(0xFF22C55E),
    warning: Color(0xFFF59E0B),
    error: Color(0xFFF87171),
  );

  @override
  AppTokens copyWith({
    Color? border,
    Color? surfaceAlt,
    Color? textSecondary,
    Color? success,
    Color? warning,
    Color? error,
  }) {
    return AppTokens(
      border: border ?? this.border,
      surfaceAlt: surfaceAlt ?? this.surfaceAlt,
      textSecondary: textSecondary ?? this.textSecondary,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      error: error ?? this.error,
    );
  }

  @override
  AppTokens lerp(ThemeExtension<AppTokens>? other, double t) {
    if (other is! AppTokens) return this;
    return AppTokens(
      border: Color.lerp(border, other.border, t)!,
      surfaceAlt: Color.lerp(surfaceAlt, other.surfaceAlt, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      error: Color.lerp(error, other.error, t)!,
    );
  }
}

/// Short access: `context.tokens.border`, `context.text.titleLarge`.
extension ThemeX on BuildContext {
  AppTokens get tokens => Theme.of(this).extension<AppTokens>()!;
  TextTheme get text => Theme.of(this).textTheme;
  ColorScheme get colors => Theme.of(this).colorScheme;
}

/// Special text styles shared across screens.
class AppText {
  AppText._();

  static const _tabular = [FontFeature.tabularFigures()];

  /// Prices: 18–22 px semibold with tabular figures.
  static TextStyle price(BuildContext context, {double size = 18}) => TextStyle(
    fontSize: size,
    fontWeight: FontWeight.w600,
    color: context.colors.onSurface,
    fontFeatures: _tabular,
    letterSpacing: -0.2,
  );

  /// Technical values (specs, watts, sizes) with tabular figures.
  static TextStyle spec(BuildContext context, {Color? color}) =>
      TextStyle(fontSize: 13, height: 1.35, color: color ?? context.tokens.textSecondary, fontFeatures: _tabular);

  /// Small caption above a value ("Total", "Remaining").
  static TextStyle caption(BuildContext context) =>
      TextStyle(fontSize: 12, color: context.tokens.textSecondary, fontWeight: FontWeight.w500);
}

/// Material 3 light and dark themes built from the PCBuilder design tokens.
class AppTheme {
  AppTheme._();

  static ThemeData get light => _build(
    brightness: Brightness.light,
    background: AppColors.lightBackground,
    surface: AppColors.lightSurface,
    surfaceAlt: AppColors.lightSurfaceAlt,
    text: AppColors.lightText,
    textSecondary: AppColors.lightTextSecondary,
    border: AppColors.lightBorder,
    accent: AppColors.lightAccent,
    tokens: AppTokens.light,
  );

  static ThemeData get dark => _build(
    brightness: Brightness.dark,
    background: AppColors.darkBackground,
    surface: AppColors.darkSurface,
    surfaceAlt: AppColors.darkSurfaceAlt,
    text: AppColors.darkText,
    textSecondary: AppColors.darkTextSecondary,
    border: AppColors.darkBorder,
    accent: AppColors.darkAccent,
    tokens: AppTokens.dark,
  );

  static TextTheme _textTheme(Color text, Color secondary) {
    const tabular = [FontFeature.tabularFigures()];
    return TextTheme(
      // Screen title 26 / semibold.
      headlineSmall: TextStyle(
        fontSize: 26,
        height: 1.2,
        fontWeight: FontWeight.w600,
        color: text,
        letterSpacing: -0.4,
      ),
      // Section heading 18 / semibold.
      titleLarge: TextStyle(fontSize: 20, height: 1.25, fontWeight: FontWeight.w600, color: text, letterSpacing: -0.2),
      titleMedium: TextStyle(fontSize: 17, height: 1.3, fontWeight: FontWeight.w600, color: text),
      // Product title 15 / medium.
      titleSmall: TextStyle(fontSize: 15, height: 1.3, fontWeight: FontWeight.w500, color: text),
      bodyLarge: TextStyle(fontSize: 16, height: 1.45, color: text),
      bodyMedium: TextStyle(fontSize: 14, height: 1.45, color: text),
      // Supporting text 12–13.
      bodySmall: TextStyle(fontSize: 13, height: 1.4, color: secondary, fontFeatures: tabular),
      labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: text),
      labelMedium: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: secondary),
      labelSmall: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: secondary, letterSpacing: 0.2),
    );
  }

  static ThemeData _build({
    required Brightness brightness,
    required Color background,
    required Color surface,
    required Color surfaceAlt,
    required Color text,
    required Color textSecondary,
    required Color border,
    required Color accent,
    required AppTokens tokens,
  }) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: accent,
      onPrimary: Colors.white,
      primaryContainer: accent.withValues(alpha: 0.12),
      onPrimaryContainer: accent,
      secondary: accent,
      onSecondary: Colors.white,
      error: tokens.error,
      onError: Colors.white,
      surface: surface,
      onSurface: text,
      onSurfaceVariant: textSecondary,
      surfaceContainerLowest: surface,
      surfaceContainerLow: surface,
      surfaceContainer: surface,
      surfaceContainerHigh: surfaceAlt,
      surfaceContainerHighest: surfaceAlt,
      outline: border,
      outlineVariant: border,
      shadow: Colors.black,
    );
    final textTheme = _textTheme(text, textSecondary);
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(Radii.md),
      borderSide: BorderSide(color: border),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      textTheme: textTheme,
      scaffoldBackgroundColor: background,
      extensions: [tokens],
      splashFactory: InkSparkle.splashFactory,
      visualDensity: VisualDensity.standard,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        foregroundColor: text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleSpacing: Insets.screen,
        titleTextStyle: textTheme.titleMedium,
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.card),
          side: BorderSide(color: border),
        ),
      ),
      dividerTheme: DividerThemeData(color: border, thickness: 1, space: 1),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 64,
        indicatorColor: accent.withValues(alpha: 0.12),
        indicatorShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.sm)),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w500,
            color: states.contains(WidgetState.selected) ? text : textSecondary,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(size: 22, color: states.contains(WidgetState.selected) ? accent : textSecondary),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: surface,
        indicatorColor: accent.withValues(alpha: 0.12),
        selectedIconTheme: IconThemeData(color: accent),
        unselectedIconTheme: IconThemeData(color: textSecondary),
        selectedLabelTextStyle: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: text),
        unselectedLabelTextStyle: TextStyle(fontSize: 12, color: textSecondary),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: Insets.md, vertical: Insets.md),
        hintStyle: TextStyle(color: textSecondary, fontSize: 14),
        prefixIconColor: textSecondary,
        suffixIconColor: textSecondary,
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: inputBorder.copyWith(borderSide: BorderSide(color: accent, width: 1.5)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          // Dark theme: a deeper shade of the accent keeps white button text
          // above 4.5:1 contrast (the bright accent is used for icons/links).
          backgroundColor: brightness == Brightness.dark ? const Color(0xFF4A68E8) : accent,
          foregroundColor: Colors.white,
          disabledBackgroundColor: surfaceAlt,
          disabledForegroundColor: textSecondary,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: Insets.xl),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.md)),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          foregroundColor: text,
          side: BorderSide(color: border),
          padding: const EdgeInsets.symmetric(horizontal: Insets.lg),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.md)),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: accent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.sm)),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: text,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.md)),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surface,
        selectedColor: accent.withValues(alpha: 0.12),
        side: BorderSide(color: border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.sm)),
        labelStyle: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: text),
        secondaryLabelStyle: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: accent),
        showCheckmark: false,
        padding: const EdgeInsets.symmetric(horizontal: Insets.sm),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: accent.withValues(alpha: 0.12),
          selectedForegroundColor: accent,
          side: BorderSide(color: border),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.md)),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: border,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.sheet))),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.card)),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.md),
          side: BorderSide(color: border),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: brightness == Brightness.dark ? AppColors.lightSurface : AppColors.darkSurface,
        contentTextStyle: TextStyle(
          color: brightness == Brightness.dark ? AppColors.lightText : AppColors.darkText,
          fontSize: 14,
        ),
        actionTextColor: brightness == Brightness.dark ? AppColors.lightAccent : AppColors.darkAccent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.md)),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : null),
        trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? accent : null),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: accent, linearTrackColor: surfaceAlt),
      listTileTheme: ListTileThemeData(
        iconColor: textSecondary,
        titleTextStyle: textTheme.bodyLarge,
        subtitleTextStyle: textTheme.bodySmall,
        contentPadding: const EdgeInsets.symmetric(horizontal: Insets.lg),
        minVerticalPadding: Insets.md,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(color: text, borderRadius: BorderRadius.circular(Radii.sm)),
        textStyle: TextStyle(color: background, fontSize: 12),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
    );
  }
}
