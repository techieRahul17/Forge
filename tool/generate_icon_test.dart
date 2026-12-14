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
const _bg1 = Color(0xFF07080C);
const _bg2 = Color(0xFF1A1E2A);

Future<void> _write(String path, void Function(Canvas c) paint) async {
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec, const Rect.fromLTWH(0, 0, _size, _size));
  paint(canvas);
  final img = await rec.endRecording().toImage(_size.toInt(), _size.toInt());
  final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
  final file = File(path)..createSync(recursive: true);
  file.writeAsBytesSync(bytes!.buffer.asUint8List());
}

void _background(Canvas c) {
  const rect = Rect.fromLTWH(0, 0, _size, _size);
  c.drawRect(
    rect,
    Paint()
      ..shader = const LinearGradient(
        colors: [_bg2, _bg1],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(rect),
  );
  // Molten glow behind the mark.
  c.drawCircle(
    const Offset(_size / 2, _size * 0.52),
    _size * 0.46,
    Paint()
      ..shader =
          RadialGradient(
            colors: [
              AppColors.volt.withValues(alpha: 0.20),
              AppColors.ember.withValues(alpha: 0.06),
              Colors.transparent,
            ],
            stops: const [0, 0.55, 1],
          ).createShader(
            Rect.fromCircle(center: const Offset(_size / 2, _size * 0.52), radius: _size * 0.46),
          ),
  );
}

void _logo(Canvas c, double scale) {
  final s = _size * scale;
  c.save();
  c.translate((_size - s) / 2, (_size - s) / 2);
  ForgeLogoPainter(colors: const [AppColors.volt, AppColors.ember]).paint(c, Size.square(s));
  c.restore();
}

void main() {
  testWidgets('generate launcher icon artwork', (tester) async {
    await tester.runAsync(() async {
      // iOS, web and pre-Oreo Android: full-bleed and opaque. Android 8+ uses
      // the vector adaptive icon in android/app/src/main/res/drawable.
      await _write('assets/icon/icon.png', (c) {
        _background(c);
        _logo(c, 0.70);
      });
    });
    expect(File('assets/icon/icon.png').existsSync(), isTrue);
  });
}
