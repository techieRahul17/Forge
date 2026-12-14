import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models/avatar.dart';
import '../../data/models/user_profile.dart';

/// Draws the athlete from an [AvatarSpec].
///
/// The figure is constructed anatomically rather than assembled from sprites:
/// every outline is a list of landmark points (neck, deltoid cap, armpit, rib,
/// waist, hip crest…) run through a Catmull-Rom smoother, and the landmark
/// *positions* are functions of real body metrics. That is what makes the
/// avatar honest — as body fat drops the waist and hip landmarks pull in, as
/// lean mass climbs the deltoid and thigh landmarks push out, and the silhouette
/// changes because the body changed, not because a new sprite was swapped in.
///
/// Proportions follow a 7.5-head figure, so the head reads as a head at every
/// size from the 26 px leaderboard chip to the full-screen hero.
class AvatarPainter extends CustomPainter {
  const AvatarPainter({
    required this.spec,
    required this.accent,
    this.pulse = 0,
    this.detail = true,
  });

  final AvatarSpec spec;
  final Color accent;

  /// 0..1 breathing animation phase.
  final double pulse;

  /// Face, striations and gear. Off for tiny chips where it just muddies.
  final bool detail;

  // Vertical landmarks, in units of 1/100th of the figure's height.
  static const _chinY = 12.6;
  static const _shoulderY = 16.6;
  static const _chestY = 26.0;
  static const _waistY = 38.0;
  static const _hipY = 46.5;
  static const _crotchY = 50.5;
  static const _kneeY = 70.0;
  static const _ankleY = 93.0;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Taller athletes fill more of the box.
    final figureH = h * (0.80 + spec.height * 0.13);
    final top = (h - figureH) / 2 - h * 0.01;
    final cx = w / 2;
    final unit = figureH / 100;

    Offset p(double ux, double uy) => Offset(cx + ux * unit, top + uy * unit);

    final breathe = 1 + math.sin(pulse * math.pi * 2) * 0.010;
    final m = spec.muscle;
    final f = spec.waist;
    final pump = spec.pump;

    // ---- Half-widths, in units ----
    final headHalf = 4.55;
    final neckHalf = 2.05 + m * 1.15 + f * 0.35;
    final shoulderHalf = (8.4 + m * 4.7 + f * 0.9 + pump * 0.6) * breathe;
    final chestHalf = shoulderHalf * 0.80 + pump * 0.35;
    final waistHalf = 4.5 + f * 5.9 - m * 0.35;
    final ribHalf = waistHalf * 1.02 + chestHalf * 0.12;
    final hipHalf = 6.1 + f * 2.9 + (spec.sex == Sex.female ? 1.9 : 0);
    final thighHalf = 3.3 + m * 1.5 + f * 1.6;
    final kneeHalf = 2.2 + m * 0.35 + f * 0.45;
    final calfHalf = 2.5 + m * 0.95 + f * 0.55;
    final ankleHalf = 1.45 + f * 0.3;
    final deltHalf = 2.85 + m * 1.55 + pump * 0.45;
    final bicepHalf = 2.15 + m * 1.35 + f * 0.5 + pump * 0.4;
    final elbowHalf = 1.7 + m * 0.3;
    final foreHalf = 1.9 + m * 0.8 + f * 0.3;
    final wristHalf = 1.2 + m * 0.15;

    final skin = spec.skin;
    final shade = Color.lerp(skin, const Color(0xFF3A2116), 0.34)!;
    final lit = Color.lerp(skin, Colors.white, 0.22)!;

    final bodyPaint = Paint()
      ..shader =
          LinearGradient(
            colors: [lit, skin, shade],
            stops: const [0.0, 0.45, 1.0],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ).createShader(
            Rect.fromLTWH(cx - shoulderHalf * unit, top, shoulderHalf * 2 * unit, figureH),
          );

    // ---- Ground shadow + aura ----
    _shadow(canvas, p(0, 100.5), hipHalf * unit * 2.1, unit);

    // ---------------------------------------------------------------- limbs
    // Far-side limbs first, darkened, so the figure has depth instead of
    // reading as a flat decal.
    final farPaint = Paint()..color = Color.lerp(shade, Colors.black, 0.16)!;

    for (final pass in [0, 1]) {
      final isFar = pass == 0;
      final paint = isFar ? farPaint : bodyPaint;
      final side = isFar ? -1.0 : 1.0;
      final offset = isFar ? -0.9 : 0.0; // far limbs sit slightly inboard

      // Leg
      canvas.drawPath(
        _tube(
          [
            p(side * (hipHalf * 0.46 + offset), _hipY + 1),
            p(side * (hipHalf * 0.50 + offset), 58),
            p(side * (hipHalf * 0.48 + offset), _kneeY),
            p(side * (hipHalf * 0.45 + offset), 79),
            p(side * (hipHalf * 0.43 + offset), _ankleY),
          ],
          [
            thighHalf * 1.12,
            thighHalf,
            kneeHalf,
            calfHalf,
            ankleHalf,
          ].map((v) => v * unit).toList(),
        ),
        paint,
      );

      // Arm
      canvas.drawPath(
        _tube(
          [
            p(side * (shoulderHalf * 0.80 + offset), _shoulderY + 2.6),
            p(side * (shoulderHalf * 0.93 + offset), 27.5),
            p(side * (shoulderHalf * 1.00 + offset), 34.8),
            p(side * (shoulderHalf * 1.05 + offset), 41.5),
            p(side * (shoulderHalf * 1.07 + offset), 48.5),
            p(side * (shoulderHalf * 1.07 + offset), 53.5),
          ],
          [
            deltHalf,
            bicepHalf,
            elbowHalf,
            foreHalf,
            wristHalf,
            wristHalf * 1.35,
          ].map((v) => v * unit).toList(),
        ),
        paint,
      );

      if (isFar) {
        // Torso goes on top of the far limbs and under the near ones.
        _paintTorso(
          canvas,
          p,
          unit,
          bodyPaint,
          neckHalf,
          shoulderHalf,
          chestHalf,
          ribHalf,
          waistHalf,
          hipHalf,
          m,
        );
      }
    }

    // ---------------------------------------------------------------- shoes
    for (final side in [-1.0, 1.0]) {
      _shoe(canvas, p(side * hipHalf * 0.43, _ankleY), unit, side, accent);
    }

    // -------------------------------------------------------------- clothing
    _clothes(canvas, p, unit, shoulderHalf, chestHalf, waistHalf, hipHalf, thighHalf);

    // ------------------------------------------------------------ neck, head
    canvas.drawPath(
      _tube(
        [p(0, _chinY - 0.5), p(0, _shoulderY + 1.5)],
        [neckHalf * unit, neckHalf * 1.35 * unit],
      ),
      Paint()..color = Color.lerp(skin, Colors.black, 0.10)!,
    );

    _head(canvas, p, unit, headHalf, bodyPaint, skin);

    // ----------------------------------------------------------- definition
    if (detail) {
      _definition(
        canvas,
        p,
        unit,
        chestHalf,
        waistHalf,
        hipHalf,
        thighHalf,
        bicepHalf,
        shoulderHalf,
        deltHalf,
      );
      _gear(canvas, p, unit, headHalf, waistHalf, shoulderHalf);
    }

    // Rim light down the right edge — separates the figure from the background
    // and is most of why it reads as lit rather than filled.
    _rimLight(canvas, p, unit, shoulderHalf, waistHalf, hipHalf, thighHalf);
  }

  // ------------------------------------------------------------------ pieces

  void _paintTorso(
    Canvas canvas,
    Offset Function(double, double) p,
    double unit,
    Paint body,
    double neckHalf,
    double shoulderHalf,
    double chestHalf,
    double ribHalf,
    double waistHalf,
    double hipHalf,
    double m,
  ) {
    final right = <Offset>[
      p(neckHalf * 0.95, _shoulderY - 2.2),
      p(shoulderHalf * 0.52, _shoulderY - 1.0 - m * 0.9), // trap slope
      p(shoulderHalf * 0.94, _shoulderY + 1.6), // deltoid cap
      p(shoulderHalf * 0.88, _shoulderY + 6.4), // armpit
      p(chestHalf, _chestY), // chest / lat flare
      p(ribHalf, 32.0), // ribcage
      p(waistHalf, _waistY), // waist
      p(hipHalf * 0.95, 43.0), // iliac crest rise
      p(hipHalf, _hipY), // hip, widest
      p(hipHalf * 0.80, _crotchY),
    ];

    final outline = <Offset>[
      ...right,
      ...right.reversed.map((o) => Offset(2 * p(0, 0).dx - o.dx, o.dy)),
    ];

    final path = _smooth(outline, closed: true);
    canvas.drawPath(path, body);

    // Ambient occlusion down the shaded side.
    canvas.save();
    canvas.clipPath(path);
    canvas.drawRect(
      Rect.fromLTWH(
        p(0, 0).dx,
        p(0, _shoulderY).dy,
        shoulderHalf * unit * 1.2,
        (_crotchY - _shoulderY) * unit,
      ),
      Paint()
        ..shader =
            LinearGradient(
              colors: [Colors.transparent, Colors.black.withValues(alpha: 0.20)],
            ).createShader(
              Rect.fromLTWH(
                p(0, 0).dx,
                p(0, _shoulderY).dy,
                shoulderHalf * unit * 1.2,
                (_crotchY - _shoulderY) * unit,
              ),
            ),
    );
    canvas.restore();
  }

  void _head(
    Canvas canvas,
    Offset Function(double, double) p,
    double unit,
    double headHalf,
    Paint body,
    Color skin,
  ) {
    final cy = _chinY * 0.52;

    // Skull + jaw: an egg, narrower at the chin.
    final head = _smooth([
      p(0, -0.4),
      p(headHalf * 0.80, 1.0),
      p(headHalf, 4.6),
      p(headHalf * 0.94, 7.8),
      p(headHalf * 0.66, 10.8),
      p(0, _chinY),
      p(-headHalf * 0.66, 10.8),
      p(-headHalf * 0.94, 7.8),
      p(-headHalf, 4.6),
      p(-headHalf * 0.80, 1.0),
    ], closed: true);
    canvas.drawPath(head, body);

    // Ears
    for (final s in [-1.0, 1.0]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: p(s * headHalf * 0.98, cy + 1.2),
          width: unit * 1.5,
          height: unit * 2.6,
        ),
        Paint()..color = Color.lerp(skin, Colors.black, 0.12)!,
      );
    }

    _hair(canvas, p, unit, headHalf);

    if (!detail) return;

    // ---- Face ----
    final eyeY = cy + 1.4;
    final ink = Paint()..color = const Color(0xFF20242E);

    for (final s in [-1.0, 1.0]) {
      // Eye
      canvas.drawOval(
        Rect.fromCenter(
          center: p(s * headHalf * 0.42, eyeY),
          width: unit * 1.5,
          height: unit * 1.15,
        ),
        Paint()..color = Colors.white.withValues(alpha: 0.92),
      );
      canvas.drawCircle(p(s * headHalf * 0.42, eyeY), unit * 0.46, ink);

      // Brow — angled inward, which is what gives the face its game face.
      canvas.drawLine(
        p(s * headHalf * 0.70, eyeY - 1.9),
        p(s * headHalf * 0.18, eyeY - 2.3),
        Paint()
          ..color = spec.hair
          ..strokeWidth = unit * 0.62
          ..strokeCap = StrokeCap.round,
      );
    }

    // Nose: a shadow, not an outline.
    canvas.drawLine(
      p(0, eyeY + 0.9),
      p(-headHalf * 0.12, eyeY + 2.6),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.16)
        ..strokeWidth = unit * 0.42
        ..strokeCap = StrokeCap.round,
    );

    // Mouth
    canvas.drawArc(
      Rect.fromCenter(center: p(0, eyeY + 4.0), width: unit * 2.6, height: unit * 1.9),
      0.25,
      math.pi - 0.5,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = const Color(0xFF7A4A42)
        ..strokeWidth = unit * 0.42
        ..strokeCap = StrokeCap.round,
    );
  }

  void _hair(Canvas canvas, Offset Function(double, double) p, double unit, double hh) {
    final paint = Paint()..color = spec.hair;
    final style = spec.hairStyle.abs() % 6;

    // Every style shares a skull cap; the differences hang off it.
    final capDepth = style == 1 ? 4.2 : 5.4;
    canvas.drawPath(
      _smooth([
        p(-hh * 1.01, capDepth),
        p(-hh * 0.94, 1.4),
        p(0, -1.0),
        p(hh * 0.94, 1.4),
        p(hh * 1.01, capDepth),
        p(hh * 0.62, capDepth - 1.4),
        p(0, capDepth - 0.2),
        p(-hh * 0.62, capDepth - 1.4),
      ], closed: true),
      paint,
    );

    switch (style) {
      case 2: // Tied back
        canvas.drawOval(
          Rect.fromCenter(center: p(hh * 1.15, 5.5), width: unit * 2.6, height: unit * 5.4),
          paint,
        );
      case 3: // Long
        for (final s in [-1.0, 1.0]) {
          canvas.drawPath(
            _smooth([
              p(s * hh * 1.00, 2.6),
              p(s * hh * 1.18, 8.0),
              p(s * hh * 1.10, 15.0),
              p(s * hh * 0.72, 15.6),
              p(s * hh * 0.80, 8.0),
            ], closed: true),
            paint,
          );
        }
      case 4: // Bun
        canvas.drawCircle(p(0, -1.8), unit * 2.5, paint);
      case 5: // Curls
        for (var i = 0; i < 6; i++) {
          final a = math.pi * (0.08 + i * 0.168);
          canvas.drawCircle(
            p(-math.cos(a) * hh * 0.95, 1.6 - math.sin(a) * 2.6),
            unit * 1.5,
            paint,
          );
        }
      default:
        break;
    }
  }

  void _clothes(
    Canvas canvas,
    Offset Function(double, double) p,
    double unit,
    double shoulderHalf,
    double chestHalf,
    double waistHalf,
    double hipHalf,
    double thighHalf,
  ) {
    // ---- Shorts ----
    final shortsTop = 41.5;
    final shortsBottom = 60.0;
    final shorts = _smooth([
      p(-hipHalf * 1.02, shortsTop),
      p(hipHalf * 1.02, shortsTop),
      p(hipHalf * 1.06, _hipY + 2),
      p(hipHalf * 0.92, shortsBottom),
      p(hipHalf * 0.10, shortsBottom - 1),
      p(0, _crotchY + 1.5),
      p(-hipHalf * 0.10, shortsBottom - 1),
      p(-hipHalf * 0.92, shortsBottom),
      p(-hipHalf * 1.06, _hipY + 2),
    ], closed: true);

    canvas.drawPath(
      shorts,
      Paint()
        ..shader =
            LinearGradient(
              colors: [const Color(0xFF262B39), const Color(0xFF14171F)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ).createShader(
              Rect.fromLTWH(
                p(-hipHalf * 1.1, 0).dx,
                p(0, shortsTop).dy,
                hipHalf * 2.2 * unit,
                (shortsBottom - shortsTop) * unit,
              ),
            ),
    );

    // Waistband + a side stripe in the tier accent.
    canvas.drawRect(
      Rect.fromLTWH(
        p(-hipHalf * 1.02, shortsTop).dx,
        p(0, shortsTop).dy,
        hipHalf * 2.04 * unit,
        unit * 1.5,
      ),
      Paint()..color = accent.withValues(alpha: 0.85),
    );
    for (final s in [-1.0, 1.0]) {
      canvas.drawRect(
        Rect.fromLTWH(
          p(s * hipHalf * 0.96, 0).dx - unit * 0.3,
          p(0, shortsTop + 2).dy,
          unit * 0.6,
          unit * (shortsBottom - shortsTop - 4),
        ),
        Paint()..color = accent.withValues(alpha: 0.55),
      );
    }

    // ---- Top ----
    final topPaint = Paint()
      ..shader =
          LinearGradient(
            colors: [
              Color.lerp(accent, Colors.white, 0.18)!,
              Color.lerp(accent, Colors.black, 0.30)!,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ).createShader(
            Rect.fromLTWH(
              p(-shoulderHalf, 0).dx,
              p(0, _shoulderY).dy,
              shoulderHalf * 2 * unit,
              24 * unit,
            ),
          );

    if (spec.sex == Sex.female) {
      // Sports bra: band plus two straps to the shoulders.
      canvas.drawPath(
        _smooth([
          p(-chestHalf * 1.02, _chestY - 3.4),
          p(0, _chestY - 2.2),
          p(chestHalf * 1.02, _chestY - 3.4),
          p(chestHalf * 1.00, _chestY + 3.6),
          p(0, _chestY + 4.4),
          p(-chestHalf * 1.00, _chestY + 3.6),
        ], closed: true),
        topPaint,
      );
      for (final s in [-1.0, 1.0]) {
        canvas.drawPath(
          _tube(
            [p(s * chestHalf * 0.72, _chestY - 3.0), p(s * shoulderHalf * 0.62, _shoulderY + 0.6)],
            [unit * 1.0, unit * 1.2],
          ),
          topPaint,
        );
      }
    } else {
      // Tank: scooped neckline, cut-away armholes.
      canvas.drawPath(
        _smooth([
          p(-shoulderHalf * 0.60, _shoulderY + 0.4),
          p(-shoulderHalf * 0.24, _shoulderY + 3.2), // neckline scoop
          p(shoulderHalf * 0.24, _shoulderY + 3.2),
          p(shoulderHalf * 0.60, _shoulderY + 0.4),
          p(shoulderHalf * 0.74, _shoulderY + 6.6), // armhole
          p(chestHalf * 0.99, _chestY + 1),
          p(waistHalf * 1.05, _waistY - 1),
          p(waistHalf * 1.02, _waistY + 3.5),
          p(-waistHalf * 1.02, _waistY + 3.5),
          p(-waistHalf * 1.05, _waistY - 1),
          p(-chestHalf * 0.99, _chestY + 1),
          p(-shoulderHalf * 0.74, _shoulderY + 6.6),
        ], closed: true),
        topPaint,
      );
    }
  }

  void _definition(
    Canvas canvas,
    Offset Function(double, double) p,
    double unit,
    double chestHalf,
    double waistHalf,
    double hipHalf,
    double thighHalf,
    double bicepHalf,
    double shoulderHalf,
    double deltHalf,
  ) {
    // Striations fade in with lean mass and out with body fat — the single
    // clearest visual signal that a cut is working.
    final strength = (spec.muscle - spec.waist * 0.55 + spec.pump * 0.15).clamp(0.0, 1.0);
    if (strength < 0.06) return;

    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.max(0.7, unit * 0.30)
      ..color = Colors.black.withValues(alpha: 0.13 + strength * 0.24);

    // Deltoid separation
    for (final s in [-1.0, 1.0]) {
      canvas.drawArc(
        Rect.fromCenter(
          center: p(s * shoulderHalf * 0.80, _shoulderY + 3.6),
          width: deltHalf * 2.0 * unit,
          height: deltHalf * 2.4 * unit,
        ),
        s > 0 ? -1.5 : math.pi * 0.6,
        1.5,
        false,
        line,
      );
      // Bicep peak
      canvas.drawArc(
        Rect.fromCenter(
          center: p(s * shoulderHalf * 0.93, 28.5),
          width: bicepHalf * 1.5 * unit,
          height: 6 * unit,
        ),
        s > 0 ? -1.9 : math.pi * 0.9,
        1.8,
        false,
        line,
      );
    }

    // Abs — only below the top's hem, so the shirt does not look transparent.
    final absTop = _waistY + 4.0;
    canvas.drawLine(p(0, absTop), p(0, _hipY - 3.2), line); // linea alba
    for (var i = 0; i < 2; i++) {
      final y = absTop + 1.6 + i * 2.6;
      if (y > _hipY - 3.6) break;
      canvas.drawLine(p(-waistHalf * 0.58, y), p(waistHalf * 0.58, y), line);
    }
    // Obliques / the "V"
    for (final s in [-1.0, 1.0]) {
      canvas.drawLine(p(s * hipHalf * 0.78, 43.5), p(s * hipHalf * 0.26, _crotchY - 0.5), line);
    }

    // Quad sweep + calf split
    for (final s in [-1.0, 1.0]) {
      canvas.drawLine(
        p(s * hipHalf * 0.48, 61),
        p(s * (hipHalf * 0.48 + thighHalf * 0.30), _kneeY - 2.5),
        line,
      );
      canvas.drawLine(p(s * hipHalf * 0.46, 75), p(s * hipHalf * 0.46, 82), line);
    }

    // Specular highlights — a couple of soft white strokes do more for
    // "three-dimensional" than any number of dark lines.
    final hi = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = unit * 0.55
      ..color = Colors.white.withValues(alpha: 0.10 + strength * 0.14);
    canvas.drawLine(
      p(-shoulderHalf * 0.86, _shoulderY + 2),
      p(-shoulderHalf * 0.94, _shoulderY + 5.5),
      hi,
    );
    canvas.drawLine(p(-hipHalf * 0.62, 56), p(-hipHalf * 0.60, 66), hi);
  }

  void _gear(
    Canvas canvas,
    Offset Function(double, double) p,
    double unit,
    double headHalf,
    double waistHalf,
    double shoulderHalf,
  ) {
    // Headband — unlocked by a 7-day streak.
    if (spec.hasBand) {
      canvas.drawPath(
        _smooth([
          p(-headHalf * 1.02, 4.4),
          p(0, 2.9),
          p(headHalf * 1.02, 4.4),
          p(headHalf * 1.00, 6.4),
          p(0, 5.0),
          p(-headHalf * 1.00, 6.4),
        ], closed: true),
        Paint()..color = AppColors.pink,
      );
    }

    // Lifting belt — unlocked at Athlete tier.
    if (spec.hasBelt) {
      final r = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: p(0, _waistY + 2.2),
          width: waistHalf * 2.14 * unit,
          height: unit * 4.0,
        ),
        Radius.circular(unit * 1.0),
      );
      canvas.drawRRect(r, Paint()..color = const Color(0xFF6B4423));
      canvas.drawRRect(
        r.deflate(unit * 0.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = unit * 0.35
          ..color = AppColors.lime.withValues(alpha: 0.9),
      );
      canvas.drawRect(
        Rect.fromCenter(center: p(0, _waistY + 2.2), width: unit * 1.8, height: unit * 3.4),
        Paint()..color = AppColors.lime,
      );
    }

    // Wrist wraps — unlocked at Beast tier.
    if (spec.hasWraps) {
      for (final s in [-1.0, 1.0]) {
        canvas.drawRect(
          Rect.fromCenter(
            center: p(s * shoulderHalf * 1.07, 48.0),
            width: unit * 3.0,
            height: unit * 2.4,
          ),
          Paint()..color = accent,
        );
      }
    }
  }

  void _shoe(Canvas canvas, Offset ankle, double unit, double side, Color tint) {
    final path = _smooth([
      Offset(ankle.dx - unit * 1.7, ankle.dy - unit * 1.0),
      Offset(ankle.dx + unit * 1.7, ankle.dy - unit * 1.0),
      Offset(ankle.dx + side * unit * 3.6, ankle.dy + unit * 4.6),
      Offset(ankle.dx + side * unit * 3.4, ankle.dy + unit * 6.4),
      Offset(ankle.dx - side * unit * 2.0, ankle.dy + unit * 6.4),
      Offset(ankle.dx - side * unit * 2.1, ankle.dy + unit * 2.0),
    ], closed: true);

    canvas.drawPath(path, Paint()..color = const Color(0xFF1B1F2B));
    // Midsole flash.
    canvas.drawLine(
      Offset(ankle.dx - side * unit * 1.9, ankle.dy + unit * 5.3),
      Offset(ankle.dx + side * unit * 3.4, ankle.dy + unit * 5.3),
      Paint()
        ..color = tint
        ..strokeWidth = unit * 1.1
        ..strokeCap = StrokeCap.round,
    );
  }

  void _rimLight(
    Canvas canvas,
    Offset Function(double, double) p,
    double unit,
    double shoulderHalf,
    double waistHalf,
    double hipHalf,
    double thighHalf,
  ) {
    canvas.drawPath(
      _smooth([
        p(shoulderHalf * 0.92, _shoulderY + 2.0),
        p(shoulderHalf * 0.86, _shoulderY + 6.4),
        p(waistHalf * 1.06, _waistY - 2),
        p(hipHalf * 0.98, _hipY),
      ], closed: false),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = unit * 0.7
        ..strokeCap = StrokeCap.round
        ..color = accent.withValues(alpha: 0.42),
    );
  }

  void _shadow(Canvas canvas, Offset at, double width, double unit) {
    canvas.drawOval(
      Rect.fromCenter(center: at, width: width, height: unit * 3.4),
      Paint()
        ..shader = RadialGradient(
          colors: [Colors.black.withValues(alpha: 0.30), Colors.black.withValues(alpha: 0)],
        ).createShader(Rect.fromCenter(center: at, width: width, height: unit * 3.4)),
    );
  }

  // ------------------------------------------------------------------ paths

  /// A tapered limb: a smooth tube of varying half-width around a spine.
  static Path _tube(List<Offset> spine, List<double> halfWidths) {
    final left = <Offset>[];
    final right = <Offset>[];

    for (var i = 0; i < spine.length; i++) {
      final prev = spine[math.max(0, i - 1)];
      final next = spine[math.min(spine.length - 1, i + 1)];
      var t = next - prev;
      final len = t.distance;
      if (len == 0) t = const Offset(0, 1);
      t = t / (len == 0 ? 1 : len);
      final n = Offset(-t.dy, t.dx) * halfWidths[i];
      left.add(spine[i] + n);
      right.add(spine[i] - n);
    }

    return _smooth([...left, ...right.reversed], closed: true);
  }

  /// Catmull-Rom through [pts], emitted as cubic beziers.
  ///
  /// Landmark points alone give a polygonal, low-poly look; interpolating them
  /// is what makes the body read as flesh.
  static Path _smooth(List<Offset> pts, {required bool closed}) {
    final n = pts.length;
    final path = Path();
    if (n == 0) return path;
    if (n < 3) {
      path.moveTo(pts.first.dx, pts.first.dy);
      for (final o in pts.skip(1)) {
        path.lineTo(o.dx, o.dy);
      }
      return path;
    }

    Offset at(int i) => closed ? pts[(i % n + n) % n] : pts[i.clamp(0, n - 1)];

    path.moveTo(pts.first.dx, pts.first.dy);
    final segments = closed ? n : n - 1;
    for (var i = 0; i < segments; i++) {
      final p0 = at(i - 1);
      final p1 = at(i);
      final p2 = at(i + 1);
      final p3 = at(i + 2);
      final c1 = p1 + (p2 - p0) / 6;
      final c2 = p2 - (p3 - p1) / 6;
      path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
    }
    if (closed) path.close();
    return path;
  }

  @override
  bool shouldRepaint(covariant AvatarPainter old) =>
      old.spec != spec || old.accent != accent || old.pulse != pulse || old.detail != detail;
}
