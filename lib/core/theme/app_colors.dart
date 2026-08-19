import 'package:flutter/material.dart';

/// FORGE palette — molten metal on forged steel.
///
/// Three accent families carry meaning across the whole app:
///  * [volt]    -> training / effort / streaks
///  * [ember]   -> nutrition / calories / fuel
///  * [plasma]  -> arena / competition / social
///
/// ## Adaptive surfaces
///
/// The app renders one brightness at a time, so the surface and text tokens
/// below are **getters** that resolve against [brightness], which `ForgeApp`
/// sets on every build. That means a widget can keep writing
/// `AppColors.surface` and get the right value in both themes without threading
/// a `BuildContext` through every painter — which matters here because several
/// of the heaviest surfaces (the avatar, the arena ladder) are CustomPainters
/// with no context at paint time.
///
/// ## Fills vs. ink
///
/// Accents stay bright constants because they are mostly used as *fills*
/// (buttons, rings, gradients) where a vivid colour is correct in both themes.
/// For **text and icons** sitting on the page background, use the matching
/// `…Ink` getter instead — bright volt on white is unreadable, so light mode
/// swaps in a deepened version that clears 4.5:1.
abstract final class AppColors {
  // -------------------------------------------------------------- brightness

  static bool _dark = true;

  /// Set once per build from the root widget. Painters and static call sites
  /// read the resolved tokens below.
  static set brightness(Brightness b) => _dark = b == Brightness.dark;

  static bool get isDark => _dark;

  static T _pick<T>(T dark, T light) => _dark ? dark : light;

  // ------------------------------------------------------- raw dark surfaces

  static const darkBg = Color(0xFF07080C);
  static const darkSurface = Color(0xFF101219);
  static const darkSurfaceHi = Color(0xFF171A24);
  static const darkStroke = Color(0xFF232735);
  static const darkStrokeSoft = Color(0x14FFFFFF);
  static const darkTextHi = Color(0xFFF3F5FA);
  static const darkTextMid = Color(0xFF9AA2B6);
  static const darkTextLow = Color(0xFF5F6779);

  // ------------------------------------------------------ raw light surfaces

  static const lightBg = Color(0xFFF6F7FB);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightSurfaceHi = Color(0xFFF0F2F8);
  static const lightStroke = Color(0xFFE3E6EF);
  static const lightStrokeSoft = Color(0x0F000000);
  static const lightTextHi = Color(0xFF0C0E14);
  static const lightTextMid = Color(0xFF5A6376);
  static const lightTextLow = Color(0xFF858DA0);

  // ------------------------------------------------------- resolved surfaces

  /// App background.
  static Color get void0 => _pick(darkBg, lightBg);

  /// Cards.
  static Color get surface => _pick(darkSurface, lightSurface);

  /// Raised cards, sheets, dialogs.
  static Color get surfaceHi => _pick(darkSurfaceHi, lightSurfaceHi);

  static Color get stroke => _pick(darkStroke, lightStroke);
  static Color get strokeSoft => _pick(darkStrokeSoft, lightStrokeSoft);

  static Color get textHi => _pick(darkTextHi, lightTextHi);
  static Color get textMid => _pick(darkTextMid, lightTextMid);
  static Color get textLow => _pick(darkTextLow, lightTextLow);

  // ---------------------------------------------------------- accents (fill)

  static const volt = Color(0xFFCCFF3D);
  static const voltDeep = Color(0xFF8FD400);
  static const ember = Color(0xFFFF7A3C);
  static const emberDeep = Color(0xFFE04E1B);
  static const plasma = Color(0xFF9B5CFF);
  static const plasmaDeep = Color(0xFF5B2BD6);
  static const aqua = Color(0xFF32E0C4);
  static const rose = Color(0xFFFF4D79);
  static const gold = Color(0xFFFFC93C);

  // ---- Macro colours (diet rings/bars) ----
  static const protein = Color(0xFF4DA3FF);
  static const carbs = Color(0xFFFFC93C);
  static const fat = Color(0xFFFF6B9D);

  // ----------------------------------------------------------- accents (ink)

  /// Deepened accents for text and icons on the page background. In dark mode
  /// these are the bright originals; in light mode they clear 4.5:1 contrast.
  static Color get voltInk => _pick(volt, const Color(0xFF4C7A00));
  static Color get emberInk => _pick(ember, const Color(0xFFC2410C));
  static Color get plasmaInk => _pick(plasma, const Color(0xFF6D28D9));
  static Color get aquaInk => _pick(aqua, const Color(0xFF0F766E));
  static Color get roseInk => _pick(rose, const Color(0xFFBE123C));
  static Color get goldInk => _pick(gold, const Color(0xFFA16207));
  static Color get proteinInk => _pick(protein, const Color(0xFF1D4ED8));
  static Color get carbsInk => _pick(carbs, const Color(0xFFA16207));
  static Color get fatInk => _pick(fat, const Color(0xFFBE185D));

  /// Ink variant for an arbitrary accent — darkens it in light mode so any
  /// dynamically-tinted label (arena tiers, routine accents) stays readable.
  static Color ink(Color accent) =>
      _dark ? accent : Color.lerp(accent, const Color(0xFF101010), 0.42)!;

  /// The colour that reads on top of a filled [accent] swatch.
  static Color on(Color accent) =>
      accent.computeLuminance() > 0.45 ? const Color(0xFF0A1400) : Colors.white;

  // ------------------------------------------------------------- gradients

  static const gVolt = LinearGradient(
    colors: [volt, Color(0xFF6FE36B)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const gEmber = LinearGradient(
    colors: [Color(0xFFFFB03C), emberDeep],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const gPlasma = LinearGradient(
    colors: [Color(0xFFC08BFF), plasmaDeep],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const gAqua = LinearGradient(
    colors: [aqua, Color(0xFF2FA8FF)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static LinearGradient get gGlass => LinearGradient(
        colors: _pick(
          const [Color(0x14FFFFFF), Color(0x05FFFFFF)],
          const [Color(0x0A000000), Color(0x03000000)],
        ),
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );

  /// Background wash used behind the hero sections of each tab.
  static LinearGradient ambient(Color seed) => LinearGradient(
        colors: [seed.withValues(alpha: _dark ? 0.22 : 0.16), Colors.transparent],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      );
}
