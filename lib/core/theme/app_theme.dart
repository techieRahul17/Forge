import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_colors.dart';
import 'app_spacing.dart';
import 'app_typography.dart';

abstract final class AppTheme {
  // These read the raw per-brightness constants rather than the adaptive
  // getters: ThemeData for *both* brightnesses is built up front, before
  // AppColors.brightness has been resolved for the frame.
  static ThemeData get dark => _build(
    brightness: Brightness.dark,
    bg: AppColors.darkBg,
    surface: AppColors.darkSurface,
    stroke: AppColors.darkStroke,
    hi: AppColors.darkTextHi,
    mid: AppColors.darkTextMid,
  );

  static ThemeData get light => _build(
    brightness: Brightness.light,
    bg: AppColors.lightBg,
    surface: AppColors.lightSurface,
    stroke: AppColors.lightStroke,
    hi: AppColors.lightTextHi,
    mid: AppColors.lightTextMid,
  );

  static ThemeData _build({
    required Brightness brightness,
    required Color bg,
    required Color surface,
    required Color stroke,
    required Color hi,
    required Color mid,
  }) {
    final isDark = brightness == Brightness.dark;
    final raised = isDark ? AppColors.darkSurfaceHi : AppColors.lightSurfaceHi;

    final scheme = ColorScheme(
      brightness: brightness,
      primary: isDark ? AppColors.volt : const Color(0xFF4C7A00),
      onPrimary: isDark ? const Color(0xFF0A1400) : Colors.white,
      secondary: AppColors.plasma,
      onSecondary: Colors.white,
      tertiary: AppColors.ember,
      onTertiary: Colors.white,
      error: AppColors.rose,
      onError: Colors.white,
      surface: surface,
      onSurface: hi,
      surfaceContainerHighest: raised,
      outline: stroke,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
      canvasColor: bg,
      textTheme: AppType.themeFor(hi, mid),
      splashFactory: InkSparkle.splashFactory,
      visualDensity: VisualDensity.adaptivePlatformDensity,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      // One motion language on every platform: a quick fade-and-slide forward
      // on Android, web and desktop; the native swipe-back slide on Apple.
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.fuchsia: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      scrollbarTheme: ScrollbarThemeData(
        radius: const Radius.circular(99),
        thickness: const WidgetStatePropertyAll(6),
        thumbColor: WidgetStatePropertyAll(mid.withValues(alpha: 0.35)),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurfaceHi : const Color(0xFF1B1F2B),
          borderRadius: Radii.rSm,
          border: Border.all(color: isDark ? AppColors.darkStroke : Colors.transparent),
        ),
        textStyle: AppType.body(12, w: FontWeight.w600, c: AppColors.darkTextHi),
        waitDuration: const Duration(milliseconds: 400),
      ),
      listTileTheme: ListTileThemeData(
        shape: const RoundedRectangleBorder(borderRadius: Radii.rMd),
        iconColor: mid,
        titleTextStyle: AppType.body(14.5, w: FontWeight.w600, c: hi),
        subtitleTextStyle: AppType.body(12.5, c: mid),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: AppType.display(20, w: FontWeight.w700, c: hi),
        iconTheme: IconThemeData(color: hi),
        systemOverlayStyle: brightness == Brightness.dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: Radii.rLg,
          side: BorderSide(color: stroke),
        ),
      ),
      dividerTheme: DividerThemeData(color: stroke, thickness: 1, space: 1),
      chipTheme: ChipThemeData(
        backgroundColor: surface,
        side: BorderSide(color: stroke),
        labelStyle: AppType.body(12.5, w: FontWeight.w600, c: mid),
        shape: const RoundedRectangleBorder(borderRadius: Radii.rSm),
        padding: const EdgeInsets.symmetric(horizontal: Gap.sm, vertical: 2),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: raised,
        hintStyle: AppType.body(14, c: isDark ? AppColors.darkTextLow : AppColors.lightTextLow),
        contentPadding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.lg),
        border: OutlineInputBorder(
          borderRadius: Radii.rMd,
          borderSide: BorderSide(color: stroke),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: Radii.rMd,
          borderSide: BorderSide(color: stroke),
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: Radii.rMd,
          borderSide: BorderSide(color: AppColors.volt, width: 1.6),
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: scheme.primary,
        inactiveTrackColor: stroke,
        thumbColor: scheme.primary,
        overlayColor: scheme.primary.withValues(alpha: 0.15),
        trackHeight: 6,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? scheme.onPrimary : mid,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? scheme.primary : stroke,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      snackBarTheme: SnackBarThemeData(
        // Inverted, so a toast reads as an overlay rather than another card.
        backgroundColor: isDark ? AppColors.darkSurfaceHi : const Color(0xFF1B1F2B),
        contentTextStyle: AppType.body(13.5, c: AppColors.darkTextHi),
        actionTextColor: AppColors.volt,
        behavior: SnackBarBehavior.floating,
        shape: const RoundedRectangleBorder(borderRadius: Radii.rMd),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: raised,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: AppType.display(19, w: FontWeight.w700, c: hi),
        contentTextStyle: AppType.body(13.5, h: 1.5, c: mid),
        shape: const RoundedRectangleBorder(borderRadius: Radii.rLg),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radii.xl)),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: scheme.primary),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: scheme.primary),
    );
  }
}
