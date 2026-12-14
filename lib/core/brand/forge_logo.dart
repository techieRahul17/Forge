import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_colors.dart';

/// FORGE's identity, drawn rather than shipped as bitmaps.
///
/// The mark is an anvil struck by a bolt — "you are the
/// metal, training is the hammer". Because it is a painter it stays crisp at
/// every size from the 20 px app-bar chip to the 200 px splash, and it can be
/// re-tinted per surface (arena tiers recolour it) without new assets.
abstract final class Brand {
  static const name = 'FORGE';
  static const tagline = 'Forge yourself.';
  static const longTagline = 'Train. Eat. Compete. Forge yourself.';
}

/// The FORGE badge.
class ForgeLogo extends StatelessWidget {
  const ForgeLogo({super.key, this.size = 64, this.colors, this.showPlate = false});

  final double size;

  /// Anvil and bolt colours. Arena tiers pass their own pair.
  final List<Color>? colors;

  /// Draws the mark on a hex plate, for arena badges.
  final bool showPlate;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: ForgeLogoPainter(
          colors: colors ?? [AppColors.limeInk, AppColors.pinkInk],
          showPlate: showPlate,
          plate: AppColors.surfaceHi,
        ),
      ),
    );
  }
}

class ForgeLogoPainter extends CustomPainter {
  const ForgeLogoPainter({
    required this.colors,
    this.showPlate = false,
    this.plate = AppColors.darkSurfaceHi,
  });

  /// Anvil, then bolt.
  final List<Color> colors;
  final bool showPlate;
  final Color plate;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final c = Offset(size.width / 2, size.height / 2);

    if (showPlate) canvas.drawPath(_hex(c, s * 0.49), Paint()..color = plate);

    final box = Rect.fromCenter(
      center: c.translate(0, showPlate ? s * 0.02 : s * 0.03),
      width: s * (showPlate ? 0.58 : 0.94),
      height: s * (showPlate ? 0.54 : 0.88),
    );

    // The bolt strikes down through the anvil's face. A gap is cut around it
    // so the two flat shapes stay separate at any size.
    final bolt = _bolt(box);
    canvas.saveLayer(box.inflate(s * 0.1), Paint());
    canvas.drawPath(_anvil(box), Paint()..color = colors.first);
    canvas.drawPath(
      bolt,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = box.width * 0.09
        ..strokeJoin = StrokeJoin.miter
        ..blendMode = BlendMode.clear,
    );
    canvas.restore();
    canvas.drawPath(bolt, Paint()..color = colors.last);
  }

  /// Pointy-top hexagon — reads as a forged plate / arena badge.
  Path _hex(Offset c, double r) {
    final p = Path();
    for (var i = 0; i < 6; i++) {
      final a = -math.pi / 2 + i * math.pi / 3;
      final o = Offset(c.dx + r * math.cos(a), c.dy + r * math.sin(a));
      i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
    }
    return p..close();
  }

  /// Classic anvil: horn left, flat face on top, waisted body, flared base.
  Path _anvil(Rect b) {
    double x(double t) => b.left + b.width * t;
    double y(double t) => b.top + b.height * t;

    return Path()
      // Face — the flat top the hammer lands on.
      ..moveTo(x(0.16), y(0.42))
      ..lineTo(x(0.90), y(0.42))
      ..lineTo(x(0.90), y(0.56))
      // Step down under the heel.
      ..lineTo(x(0.74), y(0.56))
      // Waist, pinched in.
      ..quadraticBezierTo(x(0.66), y(0.66), x(0.66), y(0.78))
      // Base flare.
      ..lineTo(x(0.84), y(0.86))
      ..lineTo(x(0.84), y(1.00))
      ..lineTo(x(0.16), y(1.00))
      ..lineTo(x(0.16), y(0.86))
      ..lineTo(x(0.34), y(0.78))
      ..quadraticBezierTo(x(0.34), y(0.66), x(0.26), y(0.56))
      ..lineTo(x(0.00), y(0.56))
      // Horn, tapering back up to the face.
      ..quadraticBezierTo(x(0.02), y(0.48), x(0.16), y(0.42))
      ..close();
  }

  /// Lightning bolt descending into the anvil's face.
  Path _bolt(Rect b) {
    double x(double t) => b.left + b.width * t;
    double y(double t) => b.top + b.height * t;

    return Path()
      ..moveTo(x(0.62), y(-0.06))
      ..lineTo(x(0.34), y(0.24))
      ..lineTo(x(0.50), y(0.24))
      ..lineTo(x(0.36), y(0.50))
      ..lineTo(x(0.70), y(0.16))
      ..lineTo(x(0.52), y(0.16))
      ..lineTo(x(0.70), y(-0.06))
      ..close();
  }

  @override
  bool shouldRepaint(covariant ForgeLogoPainter old) =>
      old.colors.first != colors.first ||
      old.colors.last != colors.last ||
      old.showPlate != showPlate ||
      old.plate != plate;
}

/// The wordmark: the mark plus "FORGE" in heavy condensed italics.
class ForgeWordmark extends StatelessWidget {
  const ForgeWordmark({super.key, this.size = 30, this.showMark = true, this.color});

  final double size;
  final bool showMark;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showMark) ...[ForgeLogo(size: size * 1.3), SizedBox(width: size * 0.36)],
        Text(
          Brand.name,
          style: GoogleFonts.barlowCondensed(
            fontSize: size * 1.4,
            fontWeight: FontWeight.w800,
            fontStyle: FontStyle.italic,
            height: 1.0,
            color: color ?? AppColors.textHi,
          ),
        ),
      ],
    );
  }
}
