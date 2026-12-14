import 'package:flutter/material.dart';

import '../../data/models/exercise_guide.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

/// Front and back body diagrams with the trained muscles lit up: primary
/// muscles in full [accent], secondary ones in a softer tint.
class MuscleMap extends StatelessWidget {
  const MuscleMap({
    super.key,
    required this.primary,
    this.secondary = const [],
    this.accent,
    this.showLabels = true,
  });

  final List<Muscle> primary;
  final List<Muscle> secondary;
  final Color? accent;
  final bool showLabels;

  @override
  Widget build(BuildContext context) {
    final a = accent ?? AppColors.voltInk;
    Widget figure(bool back, String label) => Expanded(
      child: Column(
        children: [
          Expanded(
            child: AspectRatio(
              aspectRatio: 100 / 200,
              child: CustomPaint(
                painter: _MusclePainter(
                  back: back,
                  primary: primary.toSet(),
                  secondary: secondary.toSet(),
                  accent: a,
                  base: AppColors.surfaceHi,
                  neutral: AppColors.textLow.withValues(alpha: AppColors.isDark ? 0.28 : 0.22),
                  outline: AppColors.stroke,
                ),
              ),
            ),
          ),
          if (showLabels) ...[const SizedBox(height: 6), Text(label, style: AppType.overline())],
        ],
      ),
    );

    return Semantics(
      label:
          'Targets ${primary.map((m) => m.label).join(', ')}'
          '${secondary.isEmpty ? '' : '. Also works ${secondary.map((m) => m.label).join(', ')}'}',
      child: ExcludeSemantics(child: Row(children: [figure(false, 'FRONT'), figure(true, 'BACK')])),
    );
  }
}

typedef _Shape = void Function(Path p, bool mirror);

class _MusclePainter extends CustomPainter {
  _MusclePainter({
    required this.back,
    required this.primary,
    required this.secondary,
    required this.accent,
    required this.base,
    required this.neutral,
    required this.outline,
  });

  final bool back;
  final Set<Muscle> primary;
  final Set<Muscle> secondary;
  final Color accent;
  final Color base;
  final Color neutral;
  final Color outline;

  // All coordinates on a 100 × 200 grid; right side authored, left mirrored.
  static double _x(double x, bool m) => m ? 100 - x : x;

  static _Shape _ellipse(double cx, double cy, double rx, double ry) =>
      (p, m) =>
          p.addOval(Rect.fromCenter(center: Offset(_x(cx, m), cy), width: rx * 2, height: ry * 2));

  static _Shape _poly(List<Offset> pts) => (p, m) {
    p.moveTo(_x(pts.first.dx, m), pts.first.dy);
    for (final o in pts.skip(1)) {
      p.lineTo(_x(o.dx, m), o.dy);
    }
    p.close();
  };

  static final Map<Muscle, List<_Shape>> _front = {
    Muscle.traps: [
      _poly(const [Offset(53, 27), Offset(62, 30), Offset(55, 33)]),
    ],
    Muscle.frontDelts: [_ellipse(64.5, 39, 4.5, 6.5)],
    Muscle.sideDelts: [_ellipse(70, 37.5, 3.6, 6.5)],
    Muscle.chest: [
      (p, m) => p.addRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTRB(m ? 33 : 51, 35, m ? 49 : 67, 52),
          topLeft: Radius.circular(m ? 6 : 2),
          topRight: Radius.circular(m ? 2 : 6),
          bottomLeft: Radius.circular(m ? 8 : 3),
          bottomRight: Radius.circular(m ? 3 : 8),
        ),
      ),
    ],
    Muscle.biceps: [_ellipse(73.5, 56, 4.2, 9)],
    Muscle.forearms: [_ellipse(77.5, 77, 3.8, 10)],
    Muscle.abs: [
      for (var r = 0; r < 4; r++)
        (p, m) => p.addRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(m ? 44 : 51, 55.0 + r * 8.5, 5, 7.2),
            const Radius.circular(2),
          ),
        ),
    ],
    Muscle.obliques: [_ellipse(60, 70, 3.6, 11)],
    Muscle.hipFlexors: [_ellipse(56, 92, 3.8, 4.5)],
    Muscle.quads: [_ellipse(59.5, 117, 7.5, 19)],
    Muscle.adductors: [_ellipse(52.6, 110, 2.8, 11)],
    Muscle.calves: [_ellipse(60.5, 157, 4.2, 12)],
  };

  static final Map<Muscle, List<_Shape>> _back = {
    Muscle.traps: [
      _poly(const [Offset(50, 25), Offset(62, 31), Offset(56, 38), Offset(50, 54)]),
    ],
    Muscle.rearDelts: [_ellipse(67.5, 38.5, 5.5, 6.5)],
    Muscle.sideDelts: [_ellipse(71, 37, 2.8, 5.5)],
    Muscle.upperBack: [
      _poly(const [Offset(51.5, 39), Offset(60, 36), Offset(61, 47), Offset(51.5, 52)]),
    ],
    Muscle.lats: [
      _poly(const [Offset(54, 50), Offset(63, 44), Offset(65, 52), Offset(60, 72), Offset(53, 78)]),
    ],
    Muscle.lowerBack: [
      (p, m) => p.addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(m ? 44.5 : 50.5, 74, 5, 14),
          const Radius.circular(2.5),
        ),
      ),
    ],
    Muscle.triceps: [_ellipse(73.5, 55, 4.2, 9)],
    Muscle.forearms: [_ellipse(77.5, 77, 3.8, 10)],
    Muscle.glutes: [_ellipse(57, 98, 8, 8.5)],
    Muscle.hamstrings: [_ellipse(58.5, 124, 7, 17)],
    Muscle.adductors: [_ellipse(52.6, 114, 2.4, 9)],
    Muscle.calves: [_ellipse(59.5, 154, 5.2, 12)],
  };

  void _silhouette(Canvas c, Paint fill, Paint line) {
    final body = Path();
    // Head + neck.
    body.addOval(Rect.fromCircle(center: const Offset(50, 14), radius: 10));
    body.addRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(45, 20, 10, 10), const Radius.circular(3)),
    );
    for (final m in [false, true]) {
      // Torso half.
      body.addPath(
        Path()
          ..moveTo(50, 27)
          ..lineTo(_x(64, m), 29)
          ..quadraticBezierTo(_x(70, m), 31, _x(68, m), 46)
          ..lineTo(_x(63, m), 66)
          ..lineTo(_x(64, m), 86)
          ..lineTo(_x(66, m), 100)
          ..lineTo(50, 102)
          ..close(),
        Offset.zero,
      );
      // Arm.
      body.addPath(
        Path()
          ..moveTo(_x(64, m), 31)
          ..quadraticBezierTo(_x(76, m), 31, _x(78, m), 46)
          ..lineTo(_x(82, m), 70)
          ..lineTo(_x(83, m), 90)
          ..lineTo(_x(79, m), 90)
          ..lineTo(_x(72, m), 68)
          ..lineTo(_x(68, m), 50)
          ..close(),
        Offset.zero,
      );
      body.addOval(Rect.fromCenter(center: Offset(_x(81, m), 95), width: 8, height: 10));
      // Leg.
      body.addPath(
        Path()
          ..moveTo(50.5, 100)
          ..lineTo(_x(66, m), 96)
          ..quadraticBezierTo(_x(69, m), 120, _x(64, m), 138)
          ..quadraticBezierTo(_x(67, m), 152, _x(63, m), 176)
          ..lineTo(_x(57, m), 178)
          ..quadraticBezierTo(_x(54, m), 156, _x(55, m), 140)
          ..quadraticBezierTo(_x(51, m), 124, 50.5, 100)
          ..close(),
        Offset.zero,
      );
      body.addOval(Rect.fromCenter(center: Offset(_x(61, m), 184), width: 10, height: 7));
    }
    c.drawPath(body, fill);
    c.drawPath(body, line);
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 200);

    _silhouette(
      canvas,
      Paint()..color = base,
      Paint()
        ..color = outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..strokeJoin = StrokeJoin.round,
    );

    final map = back ? _back : _front;
    for (final entry in map.entries) {
      final lvl = primary.contains(entry.key)
          ? 2
          : secondary.contains(entry.key)
          ? 1
          : 0;
      final path = Path();
      for (final shape in entry.value) {
        shape(path, false);
        shape(path, true);
      }
      if (lvl == 2) {
        canvas.drawPath(
          path,
          Paint()
            ..color = accent.withValues(alpha: 0.45)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
        );
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = switch (lvl) {
            2 => accent,
            1 => accent.withValues(alpha: 0.42),
            _ => neutral,
          },
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MusclePainter old) =>
      old.back != back ||
      old.accent != accent ||
      old.base != base ||
      old.primary.length != primary.length ||
      !old.primary.containsAll(primary) ||
      !old.secondary.containsAll(secondary) ||
      old.secondary.length != secondary.length;
}
