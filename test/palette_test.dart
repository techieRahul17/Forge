import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymdiet/core/theme/app_colors.dart';

/// Text on the two accents, and accents used as text, must stay readable in
/// both themes. WCAG asks for 4.5:1.
void main() {
  double contrast(Color a, Color b) {
    final (x, y) = (a.computeLuminance(), b.computeLuminance());
    return ((x > y ? x : y) + 0.05) / ((x > y ? y : x) + 0.05);
  }

  for (final b in Brightness.values) {
    test('${b.name} theme colours are readable', () {
      AppColors.brightness = b;
      final pairs = {
        'black on lime': (AppColors.onAccent, AppColors.lime),
        'black on pink': (AppColors.onAccent, AppColors.pink),
        'lime ink on card': (AppColors.limeInk, AppColors.surface),
        'pink ink on card': (AppColors.pinkInk, AppColors.surface),
        'body on page': (AppColors.textMid, AppColors.void0),
        'label on card': (AppColors.textLow, AppColors.surface),
      };
      pairs.forEach((name, p) => expect(contrast(p.$1, p.$2), greaterThan(4.5), reason: name));
      if (b == Brightness.dark) expect(AppColors.void0, const Color(0xFF000000));
    });
  }
}
