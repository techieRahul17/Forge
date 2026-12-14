import 'package:flutter/material.dart';

/// FORGE palette: true black, neutral greys, and two accents.
///
///  * [lime] is you: your actions, your progress, anything done.
///  * [pink] is everything that pushes back: working muscles, food, rest,
///    rivals, and warnings.
///
/// There is no third accent. When a screen needs another level, use white or
/// a grey, never a new hue. Accents are used flat and solid; the app has no
/// gradients and no glows.
///
/// ## Adaptive surfaces
///
/// The app renders one brightness at a time, so the surface and text tokens
/// below are **getters** that resolve against [brightness], which `ForgeApp`
/// sets on every build. Painters with no context at paint time can read them
/// too.
///
/// ## Fills vs. ink
///
/// [lime] and [pink] are for *fills*, with [onAccent] on top. For **text and
/// icons** on the page background use [limeInk] / [pinkInk]: bright lime on
/// white is unreadable, so light mode swaps in a deeper version that clears
/// 4.5:1.
abstract final class AppColors {
  // -------------------------------------------------------------- brightness

  static bool _dark = true;

  /// Set once per build from the root widget. Painters and static call sites
  /// read the resolved tokens below.
  static set brightness(Brightness b) => _dark = b == Brightness.dark;

  static bool get isDark => _dark;

  static T _pick<T>(T dark, T light) => _dark ? dark : light;

  // ------------------------------------------------------- raw dark surfaces

  static const darkBg = Color(0xFF000000);
  static const darkSurface = Color(0xFF121212);
  static const darkSurfaceHi = Color(0xFF1F1F1F);
  static const darkStroke = Color(0xFF2B2B2B);
  static const darkTextHi = Color(0xFFFFFFFF);
  static const darkTextMid = Color(0xFFB0B0B0);
  static const darkTextLow = Color(0xFF8A8A8A);

  // ------------------------------------------------------ raw light surfaces

  static const lightBg = Color(0xFFF4F4F4);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightSurfaceHi = Color(0xFFEAEAEA);
  static const lightStroke = Color(0xFFDDDDDD);
  static const lightTextHi = Color(0xFF000000);
  static const lightTextMid = Color(0xFF4D4D4D);
  static const lightTextLow = Color(0xFF6B6B6B);

  // ------------------------------------------------------- resolved surfaces

  /// App background.
  static Color get void0 => _pick(darkBg, lightBg);

  /// Cards.
  static Color get surface => _pick(darkSurface, lightSurface);

  /// Controls on a card, sheets, dialogs.
  static Color get surfaceHi => _pick(darkSurfaceHi, lightSurfaceHi);

  /// Tracks, dividers, unselected outlines.
  static Color get stroke => _pick(darkStroke, lightStroke);

  static Color get textHi => _pick(darkTextHi, lightTextHi);
  static Color get textMid => _pick(darkTextMid, lightTextMid);
  static Color get textLow => _pick(darkTextLow, lightTextLow);

  // ---------------------------------------------------------- accents (fill)

  static const lime = Color(0xFFC6FF00);
  static const pink = Color(0xFFFF3D8B);

  /// Text and icons on a solid [lime] or [pink] fill.
  static const onAccent = Color(0xFF000000);

  // ---- Macro colours (diet rings/bars) ----
  static const protein = lime;
  static const carbs = pink;
  static const fat = Color(0xFF9E9E9E);

  // ----------------------------------------------------------- accents (ink)

  static const limeDeep = Color(0xFF4A6B00);
  static const pinkDeep = Color(0xFFC2004F);

  static Color get limeInk => _pick(lime, limeDeep);
  static Color get pinkInk => _pick(pink, pinkDeep);

  /// Ink variant for an arbitrary accent: darkens it in light mode so any
  /// dynamically-tinted label (arena tiers, routine accents) stays readable.
  static Color ink(Color accent) {
    if (_dark) return accent;
    if (accent == lime) return limeDeep;
    if (accent == pink) return pinkDeep;
    return Color.lerp(accent, Colors.black, 0.5)!;
  }

  /// The colour that reads on top of a filled [accent] swatch.
  static Color on(Color accent) => accent.computeLuminance() > 0.18 ? onAccent : Colors.white;

  /// Quiet solid fill for a selected or tinted area. Opaque on purpose, so it
  /// looks the same on the page and on a card.
  static Color tint(Color accent) =>
      Color.alphaBlend(accent.withValues(alpha: _dark ? 0.16 : 0.14), surface);
}
