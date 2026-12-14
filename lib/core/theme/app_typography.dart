import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

/// One superfamily, two widths. **Barlow Condensed** carries headlines and
/// numbers: tall, tight figures like the ones stamped on weight plates, and
/// readable from across a room. **Barlow** carries everything you read.
///
/// Sizes passed in are nominal. Both faces draw smaller than their point size
/// suggests, so each builder applies one optical correction here instead of
/// every call site guessing.
///
/// `google_fonts` fetches on first run and caches. To go fully offline, drop the
/// .ttf files into `assets/fonts/` and declare them in pubspec.yaml.
abstract final class AppType {
  static const _displayScale = 1.24;
  static const _bodyScale = 1.07;

  static const _tabular = [FontFeature.tabularFigures()];

  /// Headlines. White (black in light mode) unless told otherwise.
  static TextStyle display(
    double size, {
    FontWeight w = FontWeight.w700,
    Color? c,
    double? h,
    double? ls,
  }) => GoogleFonts.barlowCondensed(
    fontSize: size * _displayScale,
    fontWeight: w == FontWeight.w800 ? FontWeight.w700 : w,
    color: c ?? AppColors.textHi,
    height: h ?? 1.08,
    letterSpacing: ls,
  );

  static TextStyle body(
    double size, {
    FontWeight w = FontWeight.w500,
    Color? c,
    double? h,
    double? ls,
  }) => GoogleFonts.barlow(
    fontSize: size * _bodyScale,
    fontWeight: w == FontWeight.w800 ? FontWeight.w700 : w,
    color: c,
    height: h,
    letterSpacing: ls,
  );

  /// Big metric readouts (weight lifted, kcal, streak days). Figures are
  /// tabular so a running timer doesn't jitter.
  static TextStyle metric(double size, {Color? c}) => GoogleFonts.barlowCondensed(
    fontSize: size * 1.34,
    fontWeight: FontWeight.w700,
    color: c ?? AppColors.textHi,
    height: 1.0,
    fontFeatures: _tabular,
  );

  /// Small label beside a metric or above a field. Sentence case.
  static TextStyle label({Color? c}) =>
      GoogleFonts.barlow(fontSize: 13, fontWeight: FontWeight.w500, color: c ?? AppColors.textLow);

  static TextTheme themeFor(Color hi, Color mid) => TextTheme(
    displayLarge: display(44, h: 0.98, c: hi),
    displayMedium: display(34, h: 1.0, c: hi),
    displaySmall: display(28, h: 1.02, c: hi),
    headlineMedium: display(22, c: hi),
    headlineSmall: display(19, c: hi),
    titleLarge: display(17, c: hi),
    titleMedium: body(15, w: FontWeight.w600, c: hi),
    bodyLarge: body(15, h: 1.45, c: hi),
    bodyMedium: body(13.5, h: 1.45, c: mid),
    bodySmall: body(12.5, h: 1.4, c: mid),
    labelLarge: body(14, w: FontWeight.w700, c: hi),
    labelSmall: label(c: mid),
  );
}
