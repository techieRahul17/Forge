import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_colors.dart';

/// FORGE's identity, drawn rather than shipped as bitmaps.
///
/// The mark is an anvil struck by a bolt inside a hex plate — "you are the
/// metal, training is the hammer". Because it is a painter it stays crisp at
/// every size from the 20 px app-bar chip to the 200 px splash, and it can be
/// re-tinted per surface (arena tiers recolour it) without new assets.
abstract final class Brand {
  static const name = 'FORGE';
  static const tagline = 'Forge yourself.';
  static const longTagline = 'Train. Eat. Compete. Forge yourself.';

  /// The two-stop identity gradient — molten metal.
  static const gradient = LinearGradient(
    colors: [AppColors.volt, AppColors.ember],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

/// The FORGE badge.
class ForgeLogo extends StatelessWidget {
  const ForgeLogo({
    super.key,
    this.size = 64,
    this.colors,
    this.showPlate = true,
    this.glow = true,
  });

  final double size;

  /// Overrides the molten gradient — arena tiers pass their own two stops.
  final List<Color>? colors;

  /// Draws the hex plate behind the anvil. Off for tiny inline marks.
  final bool showPlate;

  final bool glow;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: ForgeLogoPainter(
          colors: colors ?? const [AppColors.volt, AppColors.ember],
          showPlate: showPlate,
          glow: glow,
          dark: Theme.of(context).brightness == Brightness.dark,
        ),
      ),
    );
  }
}

class ForgeLogoPainter extends CustomPainter {
  const ForgeLogoPainter({
    required this.colors,
    this.showPlate = true,
    this.glow = true,
    this.dark = true,
  });

  final List<Color> colors;
  final bool showPlate;
  final bool glow;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final c = Offset(size.width / 2, size.height / 2);
    final r = s * 0.5;

    final molten = LinearGradient(
      colors: colors,
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ).createShader(Rect.fromCircle(center: c, radius: r));

    // ---- Hex plate ----
    if (showPlate) {
      final plate = _hex(c, r * 0.98);

      if (glow) {
        canvas.drawPath(
          plate,
          Paint()
            ..color = colors.first.withValues(alpha: 0.30)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.10),
        );
      }

      // Plate body: dark forged steel so the molten mark reads on top.
      canvas.drawPath(
        plate,
        Paint()
          ..shader = LinearGradient(
            colors: dark
                ? [const Color(0xFF1B1F2B), const Color(0xFF0B0D14)]
                : [const Color(0xFF2A303F), const Color(0xFF14171F)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ).createShader(Rect.fromCircle(center: c, radius: r)),
      );

      // Molten rim.
      canvas.drawPath(
        _hex(c, r * 0.98 - s * 0.02),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.045
          ..shader = molten,
      );

      // Top-left sheen, so the plate reads as metal not flat fill.
      canvas.save();
      canvas.clipPath(_hex(c, r * 0.98));
      canvas.drawCircle(
        c.translate(-r * 0.45, -r * 0.55),
        r * 0.75,
        Paint()
          ..shader = RadialGradient(
            colors: [Colors.white.withValues(alpha: 0.10), Colors.white.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: c.translate(-r * 0.45, -r * 0.55), radius: r * 0.75)),
      );
      canvas.restore();
    }

    // ---- Anvil + bolt, laid out in a normalised box inside the plate ----
    final boxW = s * (showPlate ? 0.60 : 0.94);
    final boxH = s * (showPlate ? 0.56 : 0.88);
    final box = Rect.fromCenter(
      center: c.translate(0, showPlate ? s * 0.035 : 0),
      width: boxW,
      height: boxH,
    );

    canvas.drawPath(_anvil(box), Paint()..shader = molten);

    // The bolt strikes down through the anvil's face — knocked out of the
    // anvil so it reads as a single cut mark rather than two stacked shapes.
    final bolt = _bolt(box);
    canvas.saveLayer(box.inflate(s * 0.2), Paint());
    canvas.drawPath(bolt, Paint()..shader = molten);
    canvas.drawPath(
      bolt,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.05
        ..blendMode = BlendMode.clear,
    );
    canvas.restore();
    canvas.drawPath(bolt, Paint()..shader = molten);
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
      old.colors != colors ||
      old.showPlate != showPlate ||
      old.glow != glow ||
      old.dark != dark;
}

/// The wordmark — logo plus "FORGE" set in wide display caps.
class ForgeWordmark extends StatelessWidget {
  const ForgeWordmark({
    super.key,
    this.size = 30,
    this.showMark = true,
    this.color,
  });

  final double size;
  final bool showMark;

  /// Solid colour instead of the molten gradient (for tight app bars).
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      Brand.name,
      style: GoogleFonts.sora(
        fontSize: size,
        fontWeight: FontWeight.w800,
        letterSpacing: size * 0.16,
        height: 1.0,
        color: color ?? Colors.white,
      ),
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showMark) ...[
          ForgeLogo(size: size * 1.35),
          SizedBox(width: size * 0.36),
        ],
        if (color != null)
          text
        else
          ShaderMask(
            shaderCallback: (r) => Brand.gradient.createShader(r),
            blendMode: BlendMode.srcIn,
            child: text,
          ),
      ],
    );
  }
}
