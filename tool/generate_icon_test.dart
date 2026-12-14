// Renders the FORGE launcher icon artwork from the same painter the app uses
// for its logo, so the icon can never drift from the in-app brand.
//
// Regenerate with:
//   flutter test tool/generate_icon_test.dart
//   dart run flutter_launcher_icons
//
// Lives under tool/ (not test/) so the normal `flutter test` run skips it.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymdiet/core/brand/forge_logo.dart';
import 'package:gymdiet/core/theme/app_colors.dart';

const _size = 1024.0;

Future<void> _write(String path, void Function(Canvas c) paint) async {
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec, const Rect.fromLTWH(0, 0, _size, _size));
  paint(canvas);
  final img = await rec.endRecording().toImage(_size.toInt(), _size.toInt());
  final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
  final file = File(path)..createSync(recursive: true);
  file.writeAsBytesSync(bytes!.buffer.asUint8List());
}

void _background(Canvas c) =>
    c.drawRect(const Rect.fromLTWH(0, 0, _size, _size), Paint()..color = AppColors.darkBg);

void _logo(Canvas c, double scale) {
  final s = _size * scale;
  c.save();
  c.translate((_size - s) / 2, (_size - s) / 2);
  ForgeLogoPainter(colors: const [AppColors.lime, AppColors.pink]).paint(c, Size.square(s));
  c.restore();
}

void main() {
  testWidgets('generate launcher icon artwork', (tester) async {
    await tester.runAsync(() async {
      // iOS, web and pre-Oreo Android: full-bleed and opaque. Android 8+ uses
      // the vector adaptive icon in android/app/src/main/res/drawable.
      await _write('assets/icon/icon.png', (c) {
        _background(c);
        _logo(c, 0.62);
      });
    });
    expect(File('assets/icon/icon.png').existsSync(), isTrue);
  });
}
