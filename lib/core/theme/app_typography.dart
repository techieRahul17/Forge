import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

/// Two families: a geometric display face for numbers/headlines that need to
/// feel like scoreboard type, and a neutral UI face for everything else.
///
/// `google_fonts` fetches on first run and caches. To go fully offline, drop the
/// .ttf files into `assets/fonts/`, declare them in pubspec.yaml and swap the
/// two builders below for `TextStyle(fontFamily: 'Sora')`.
abstract final class AppType {
  static TextStyle display(double size, {FontWeight w = FontWeight.w800, Color? c, double? h, double? ls}) =>
      GoogleFonts.sora(fontSize: size, fontWeight: w, color: c, height: h, letterSpacing: ls);

  static TextStyle body(double size, {FontWeight w = FontWeight.w500, Color? c, double? h, double? ls}) =>
      GoogleFonts.inter(fontSize: size, fontWeight: w, color: c, height: h, letterSpacing: ls);

  /// Big metric readouts (weight lifted, kcal, streak days).
  static TextStyle metric(double size, {Color? c}) =>
      GoogleFonts.sora(fontSize: size, fontWeight: FontWeight.w800, color: c, height: 1.0, letterSpacing: -1.2);

  /// Small all-caps label above a metric or section.
  static TextStyle overline({Color? c}) => GoogleFonts.inter(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.4,
        color: c ?? AppColors.textLow,
      );

  static TextTheme themeFor(Color hi, Color mid) => TextTheme(
        displayLarge: display(44, h: 1.05, ls: -1.5, c: hi),
        displayMedium: display(34, h: 1.1, ls: -1.0, c: hi),
        displaySmall: display(28, h: 1.15, ls: -0.6, c: hi),
        headlineMedium: display(22, w: FontWeight.w700, c: hi),
        headlineSmall: display(18, w: FontWeight.w700, c: hi),
        titleLarge: display(16, w: FontWeight.w700, c: hi),
        titleMedium: body(15, w: FontWeight.w600, c: hi),
        bodyLarge: body(15, h: 1.45, c: hi),
        bodyMedium: body(13.5, h: 1.45, c: mid),
        bodySmall: body(12, h: 1.4, c: mid),
        labelLarge: body(14, w: FontWeight.w700, c: hi),
        labelSmall: overline(c: mid),
      );
}
