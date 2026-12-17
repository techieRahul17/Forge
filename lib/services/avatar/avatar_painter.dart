import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models/avatar.dart';
import '../../data/models/body_shape.dart';
import '../../data/models/exercise_guide.dart';
import '../../data/models/user_profile.dart';

/// Draws a person from the centimetres in [AvatarSpec.body].
///
/// The figure is 100 units tall whatever the real height, so one unit is
/// `heightCm / 100` centimetres and every width below is a real measurement
/// divided by that. A tall thin person and a short broad one therefore come out
/// with different proportions rather than one figure stretched.
///
/// All skin is merged into a single outline before it is shaded. That is what
/// makes shoulders run into arms and hips into legs with no seams, and lets the
/// same light fall across the whole body.
class AvatarPainter extends CustomPainter {
  const AvatarPainter({
    required this.spec,
    required this.accent,
    this.back = false,
    this.showTraining = false,
    this.detail = true,
  });

  final AvatarSpec spec;
  final Color accent;

  /// Seen from behind.
  final bool back;

  /// Tint the muscles that are still recovering.
  final bool showTraining;

  /// Face, muscles and gear. Off for tiny chips where they only muddy.
  final bool detail;

  @override
  void paint(Canvas canvas, Size size) {
    // Taller people fill a little more of the box.
    final scale = size.height * (0.89 + spec.height * 0.07) / 101;
    canvas
      ..save()
      ..translate(size.width / 2, size.height * 0.985 - 100.5 * scale)
      ..scale(scale);
    _Figure(spec, accent, back: back, showTraining: showTraining, detail: detail).paint(canvas);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant AvatarPainter old) =>
      old.spec != spec ||
      old.accent != accent ||
      old.back != back ||
      old.showTraining != showTraining ||
      old.detail != detail;
}

class _Figure {
  _Figure(
    this.spec,
    this.accent, {
    required this.back,
    required this.showTraining,
    required this.detail,
  }) {
    final BodyShape b = spec.body;
    final u = 100 / b.heightCm;
    double half(double girth, double k) => girth / math.pi * k / 2 * u;

    neck = half(b.neck, 1.0);
    chest = b.chestWidth / 2 * u;
    waist = b.waistWidth / 2 * u;
    hip = b.hipWidth / 2 * u;
    arm = half(b.arm, 0.98);
    fore = half(b.forearm, 1.0);
    thigh = half(b.thigh, 0.98);
    calf = half(b.calf, 1.0);
    elbow = fore * 0.86;
    wrist = fore * 0.62;
    knee = thigh * 0.30 + calf * 0.64;
    ankle = calf * 0.56;
    shoulder = math.max(b.shoulders / 2 * u, chest + arm * 0.9);
    delt = arm * 1.10;

    final jx = shoulder - delt;
    // Arms hang clear of whatever is widest beside them.
    final ex = math.max(shoulder * 1.0, math.max(waist, chest * 0.9) + elbow + 1.1);
    final wx = math.max(ex + 1.3, hip + wrist + 2.5);
    shoulderAt = Offset(jx, 20.6);
    elbowAt = Offset(ex, 37.2);
    wristAt = Offset(wx, 50.6);

    hipC = math.max(hip - thigh * 0.98, thigh * 0.94);
    kneeC = math.max(hipC * 0.90, knee + 0.7);
    ankleC = math.max(hipC * 0.82, ankle + 1.3);

    fat = b.fat;
    def = b.definition;
    skin = spec.skin;
    shade = Color.lerp(skin, const Color(0xFF2A0F08), 0.72)!;
    female = spec.sex == Sex.female;
  }

  final AvatarSpec spec;
  final Color accent;
  final bool back;
  final bool showTraining;
  final bool detail;

  late final double neck, chest, waist, hip, arm, fore, thigh, calf;
  late final double elbow, wrist, knee, ankle, shoulder, delt;
  late final double hipC, kneeC, ankleC, fat, def;
  late final Offset shoulderAt, elbowAt, wristAt;
  late final Color skin, shade;
  late final bool female;

  /// Half width of the head at the cheekbones.
  static const head = 4.3;

  double _mix(double a, double b, double t) => a + (b - a) * t;

  // ------------------------------------------------------------------ order

  void paint(Canvas canvas) {
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(0, 99.6), width: hipC * 3.4 + 14, height: 3.2),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.1),
    );

    if (!back) _hairBehind(canvas);

    final body = _body();
    _skin(canvas, body);

    canvas
      ..save()
      ..clipPath(body);
    if (detail) {
      back ? _backMuscles(canvas) : _frontMuscles(canvas);
      _fingers(canvas);
    }
    canvas.restore();

    for (final side in const [-1.0, 1.0]) {
      _shoe(canvas, side);
    }
    _clothes(canvas, body);
    _head(canvas);
    if (detail) _gear(canvas);
  }

  // ---------------------------------------------------------------- outline

  Path _body() {
    var path = _torso();
    for (final side in const [-1.0, 1.0]) {
      path = Path.combine(PathOperation.union, path, _leg(side));
      path = Path.combine(PathOperation.union, path, _arm(side));
      path = Path.combine(PathOperation.union, path, _hand(side));
    }
    return path;
  }

  /// Half width of the trunk at height [y], used by the clothes as well.
  double _trunk(double y) {
    const ys = [25.0, 28.5, 33.0, 38.5, 43.0, 48.5, 53.0];
    final xs = [
      chest * 0.97,
      chest * 0.99,
      _mix(chest, waist, 0.62),
      waist,
      math.max(_mix(waist, hip, 0.55), waist * (0.90 + fat * 0.12)),
      hip,
      hip * 0.985,
    ];
    if (y <= ys.first) return xs.first;
    for (var i = 1; i < ys.length; i++) {
      if (y <= ys[i]) {
        final t = (y - ys[i - 1]) / (ys[i] - ys[i - 1]);
        return _mix(xs[i - 1], xs[i], t * t * (3 - 2 * t));
      }
    }
    return xs.last;
  }

  Path _torso() {
    final right = <Offset>[
      Offset(math.min(neck * 0.86, 2.9), 9.0),
      Offset(math.min(neck * 0.90, 3.5 + fat), 12.4),
      Offset(neck * 0.98, 15.2),
      Offset(neck * 1.28 + 0.3, 16.7),
      Offset(_mix(neck, shoulder, 0.46), 18.0 - def * 0.5),
      Offset(_mix(neck, shoulder, 0.70), 19.1 - def * 0.2),
      Offset(shoulderAt.dx + delt * 0.1, 22.2),
      Offset(chest * 0.97, 25.6),
      for (final y in const [28.5, 33.0, 38.5, 43.0, 48.5, 53.0]) Offset(_trunk(y), y),
      Offset(hip * 0.5, 55.5),
    ];
    return _smooth([
      ...right,
      const Offset(0, 54.6),
      ...right.reversed.map((o) => Offset(-o.dx, o.dy)),
    ]);
  }

  /// Outer and inner edge of the leg at [y].
  (double, double) _legAt(double y) {
    const ys = [52.0, 57.0, 64.0, 69.0, 72.0, 77.0, 80.5, 87.0, 93.5, 97.0];
    final outer = [
      hip,
      hipC + thigh * 1.0,
      _mix(hipC, kneeC, 0.55) + thigh * 0.88,
      kneeC + knee * 1.10,
      kneeC + knee * 0.98,
      _mix(kneeC, ankleC, 0.25) + calf * 1.02,
      _mix(kneeC, ankleC, 0.40) + calf * 0.93,
      _mix(kneeC, ankleC, 0.70) + calf * 0.66,
      ankleC + ankle,
      ankleC + ankle,
    ];
    final inner = [
      math.min(0.2, hipC - thigh),
      math.max(0.15, hipC - thigh * 0.97),
      math.max(0.25, _mix(hipC, kneeC, 0.55) - thigh * 0.84),
      kneeC - knee * 1.06,
      kneeC - knee * 0.98,
      _mix(kneeC, ankleC, 0.25) - calf * 0.95,
      _mix(kneeC, ankleC, 0.40) - calf * 0.93,
      _mix(kneeC, ankleC, 0.70) - calf * 0.62,
      ankleC - ankle,
      ankleC - ankle,
    ];
    for (var i = 1; i < ys.length; i++) {
      if (y <= ys[i]) {
        final t = ((y - ys[i - 1]) / (ys[i] - ys[i - 1])).clamp(0.0, 1.0);
        return (_mix(outer[i - 1], outer[i], t), _mix(inner[i - 1], inner[i], t));
      }
    }
    return (outer.last, inner.last);
  }

  Path _leg(double side) {
    const ys = [52.0, 57.0, 64.0, 69.0, 72.0, 77.0, 80.5, 87.0, 93.5, 97.0];
    return _smooth([
      for (final y in ys) Offset(side * _legAt(y).$1, y),
      for (final y in ys.reversed) Offset(side * _legAt(y).$2, y),
    ]);
  }

  Offset _along(Offset a, Offset b, double t) => Offset.lerp(a, b, t)!;

  Path _arm(double side) {
    final s = shoulderAt, e = elbowAt, w = wristAt;
    Offset m(Offset o) => Offset(side * o.dx, o.dy);
    return _tube(
      [
        m(Offset(s.dx - delt * 0.62, 18.75)),
        m(Offset(s.dx - delt * 0.20, 19.9)),
        m(Offset(s.dx + delt * 0.02, 21.8)),
        m(_along(s, e, 0.26)),
        m(_along(s, e, 0.52)),
        m(_along(s, e, 0.80)),
        m(e),
        m(_along(e, w, 0.26)),
        m(_along(e, w, 0.62)),
        m(w),
        m(w + (w - e) * 0.06),
      ],
      [
        delt * 0.26,
        delt * 0.82,
        delt * 1.0,
        delt * 1.0,
        arm * 1.0,
        arm * 0.88,
        elbow,
        fore * 1.04,
        fore * 0.84,
        wrist,
        wrist,
      ],
    );
  }

  // --------------------------------------------------------------- surfaces

  /// Skin with light from the upper left: an even base, edges turning away from
  /// the viewer, then the side that faces away from the light.
  void _skin(Canvas canvas, Path path) {
    final box = path.getBounds();
    canvas.drawPath(
      path,
      Paint()
        ..isAntiAlias = true
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(skin, Colors.white, 0.10)!, skin, Color.lerp(skin, shade, 0.16)!],
          stops: const [0, 0.5, 1],
        ).createShader(box),
    );
    if (!detail) return;
    canvas
      ..save()
      ..clipPath(path)
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..color = shade.withValues(alpha: 0.42)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.15),
      );
    _innerShadow(canvas, path, const Offset(-1.25, -0.35), shade.withValues(alpha: 0.42), 0.95);
    _innerShadow(canvas, path, const Offset(0.45, 0.2), Colors.white.withValues(alpha: 0.20), 0.35);
    canvas.restore();
  }

  /// Darkens the part of [path] that [path] moved by [by] no longer covers.
  void _innerShadow(Canvas canvas, Path path, Offset by, Color color, double blur) {
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(path.getBounds().inflate(8))
        ..addPath(path.shift(by), Offset.zero),
      Paint()
        ..color = color
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur),
    );
  }

  // ---------------------------------------------------------------- muscles

  /// One muscle: raised in the middle, shaded along its lower right edge.
  void _muscle(Canvas canvas, Path path, Muscle muscle, {double strength = 1, double soft = 0}) {
    final k = (strength * (0.14 + def * 0.86) * (1 - soft * (1 - def) * 0.6)).clamp(0.0, 1.0);
    final box = path.getBounds();
    final r = box.shortestSide;
    canvas
      ..save()
      ..clipPath(path);
    canvas.drawRect(
      box,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.25, -0.35),
          radius: 0.75,
          colors: [
            Colors.white.withValues(alpha: 0.20 * k),
            Colors.white.withValues(alpha: 0.05 * k),
            Colors.white.withValues(alpha: 0),
          ],
          stops: const [0, 0.55, 1],
        ).createShader(box),
    );
    _innerShadow(
      canvas,
      path,
      Offset(-r * 0.07, -r * 0.10),
      shade.withValues(alpha: 0.60 * k),
      (r * 0.15).clamp(0.32, 1.0),
    );
    canvas.restore();

    if (!showTraining) return;
    final heat = spec.fresh[muscle] ?? 0;
    if (heat <= 0.03) return;
    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.pink.withValues(alpha: 0.22 + 0.55 * heat)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.35),
    );
  }

  void _both(void Function(double side) draw) {
    draw(-1);
    draw(1);
  }

  Path _blob(double side, List<(double, double)> pts) =>
      _smooth([for (final (x, y) in pts) Offset(side * x, y)]);

  /// A spindle along the line from [a] to [b], [r] wide, moved sideways by [off].
  Path _spindle(double side, Offset a, Offset b, double r, [double off = 0]) {
    final d = b - a;
    final n = Offset(d.dy, -d.dx) / d.distance;
    Offset m(Offset o) => Offset(side * o.dx, o.dy);
    return _tube(
      [
        for (final t in const [0.0, 0.25, 0.55, 0.85, 1.0]) m(_along(a, b, t) + n * off),
      ],
      [r * 0.30, r * 0.92, r, r * 0.62, r * 0.18],
    );
  }

  void _crease(Canvas canvas, List<Offset> pts, double alpha, [double width = 0.32]) {
    canvas.drawPath(
      _smooth(pts, closed: false),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = width
        ..color = shade.withValues(alpha: alpha.clamp(0.0, 1.0))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.18),
    );
  }

  void _frontMuscles(Canvas canvas) {
    final lean = 0.2 + def * 0.8;

    _both((s) {
      // Collarbones, and the hollow of the throat between them.
      _crease(canvas, [
        Offset(s * 0.9, 19.5),
        Offset(s * shoulder * 0.34, 19.0),
        Offset(s * shoulder * 0.66, 18.9),
      ], 0.16 + 0.28 * lean);
      // The cords of the neck.
      _crease(canvas, [
        Offset(s * neck * 0.82, 14.2),
        Offset(s * neck * 0.52, 16.8),
        Offset(s * 0.6, 19.0),
      ], 0.10 + 0.22 * lean);

      _muscle(
        canvas,
        _blob(s, [
          (neck * 0.95, 16.2),
          (neck * 1.3 + 0.4, 17.4),
          (shoulder * 0.60, 18.9),
          (shoulder * 0.34, 19.2),
          (neck * 0.9, 18.4),
        ]),
        Muscle.traps,
        strength: 0.7,
      );

      // Chest, wrapping up toward the shoulder.
      _muscle(
        canvas,
        _blob(s, [
          (0.45, 21.3),
          (chest * 0.48, 20.2),
          (chest * 0.86, 21.4),
          (chest * 0.96, 24.2),
          (chest * 0.84, 27.4),
          (chest * 0.46, 29.4 + fat * 0.5),
          (0.45, 28.4),
        ]),
        Muscle.chest,
        strength: female ? 0.55 : 1,
      );

      // Shoulder cap, in two heads.
      final top = shoulderAt + Offset(-delt * 0.25, -1.6);
      _muscle(
        canvas,
        _spindle(s, top, _along(shoulderAt, elbowAt, 0.40), delt * 0.62, -delt * 0.22),
        Muscle.frontDelts,
      );
      _muscle(
        canvas,
        _spindle(
          s,
          shoulderAt + Offset(delt * 0.1, -1.4),
          _along(shoulderAt, elbowAt, 0.42),
          delt * 0.46,
          delt * 0.52,
        ),
        Muscle.sideDelts,
        strength: 0.9,
      );

      _muscle(
        canvas,
        _spindle(
          s,
          _along(shoulderAt, elbowAt, 0.34),
          _along(shoulderAt, elbowAt, 0.94),
          arm * 0.66,
          -arm * 0.12,
        ),
        Muscle.biceps,
      );
      _muscle(
        canvas,
        _spindle(
          s,
          _along(shoulderAt, elbowAt, 0.40),
          _along(shoulderAt, elbowAt, 0.86),
          arm * 0.26,
          arm * 0.78,
        ),
        Muscle.triceps,
        strength: 0.7,
      );
      for (final (off, r) in const [(0.42, 0.50), (-0.40, 0.46)]) {
        _muscle(
          canvas,
          _spindle(
            s,
            _along(elbowAt, wristAt, -0.10),
            _along(elbowAt, wristAt, 0.66),
            fore * r,
            fore * off,
          ),
          Muscle.forearms,
          strength: 0.75,
        );
      }

      // Sides of the waist.
      _muscle(
        canvas,
        _blob(s, [
          (_trunk(31) * 0.74, 31.0),
          (_trunk(34) * 0.97, 33.5),
          (_trunk(39) * 0.98, 39.0),
          (_trunk(43) * 0.92, 43.5),
          (_trunk(43) * 0.60, 43.5),
          (_trunk(38) * 0.56, 37.5),
        ]),
        Muscle.obliques,
        strength: 0.65,
        soft: 0.9,
      );
      if (def > 0.35) {
        // The fingers of muscle over the ribs, which only show when lean.
        for (var i = 0; i < 3; i++) {
          final y = 30.0 + i * 1.9;
          _crease(canvas, [
            Offset(s * _trunk(y) * 0.66, y + 0.7),
            Offset(s * _trunk(y) * 0.90, y - 0.5),
          ], (def - 0.35) * 0.65);
        }
      }
    });

    // Abs: three pairs above the navel line and a longer one below it. They
    // fade into a rounder belly as body fat goes up.
    final abs = waist.clamp(4.0, 8.5) * 0.46;
    const rows = [(30.6, 33.1), (33.5, 36.0), (36.4, 39.0), (39.5, 45.0)];
    for (final (i, (y0, y1)) in rows.indexed) {
      _both(
        (s) => _muscle(
          canvas,
          _blob(s, [
            (0.28, y0 + 0.1),
            (abs * 0.85, y0),
            (abs, (y0 + y1) / 2),
            (abs * (i == 3 ? 0.6 : 0.86), y1),
            (0.28, y1),
          ]),
          Muscle.abs,
          strength: i == 3 ? 0.6 : 0.95,
          soft: 1.6,
        ),
      );
    }
    _crease(canvas, const [Offset(0, 21), Offset(0, 25), Offset(0, 29)], 0.12 + 0.35 * lean);
    _crease(canvas, const [Offset(0, 30), Offset(0, 35), Offset(0, 39)], 0.05 + 0.35 * def);

    if (fat > 0.28) {
      final f = ((fat - 0.28) / 0.6).clamp(0.0, 1.0);
      final belly = Rect.fromCenter(
        center: const Offset(0, 38.5),
        width: waist * 1.75,
        height: 13 + f * 3,
      );
      canvas.drawOval(
        belly,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.25, -0.3),
            colors: [
              Colors.white.withValues(alpha: 0.15 * f),
              Colors.white.withValues(alpha: 0),
            ],
          ).createShader(belly),
      );
      _crease(
        canvas,
        [
          Offset(-waist * 0.74, 41.6),
          Offset(-waist * 0.3, 43.6 + f * 0.5),
          Offset(waist * 0.3, 43.6 + f * 0.5),
          Offset(waist * 0.74, 41.6),
        ],
        0.35 * f,
        0.9,
      );
    }

    // Navel.
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(0, 39.9), width: 0.75, height: 1.0),
      Paint()
        ..color = shade.withValues(alpha: 0.55)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.15),
    );

    _both((s) {
      final (o60, i60) = _legAt(58);
      final (o70, i70) = _legAt(70);
      Offset at(double y, double t) {
        final (o, i) = _legAt(y);
        return Offset(_mix(i, o, t), y);
      }

      // Outer, middle and the teardrop above the knee.
      final span = (o60 - i60) / 2;
      _muscle(canvas, _spindle(s, at(54, 0.80), at(70.2, 0.80), span * 0.40), Muscle.quads);
      _muscle(canvas, _spindle(s, at(54, 0.50), at(69.4, 0.52), span * 0.44), Muscle.quads);
      _muscle(
        canvas,
        _spindle(s, at(62.5, 0.24), at(71.4, 0.22), span * 0.36),
        Muscle.quads,
        strength: 0.95,
      );
      _muscle(
        canvas,
        _spindle(s, at(53, 0.14), at(64, 0.12), span * 0.26),
        Muscle.adductors,
        strength: 0.5,
      );

      // Kneecap.
      final k = Offset(s * (o70 + i70) / 2, 72.4);
      canvas.drawOval(
        Rect.fromCenter(center: k - const Offset(0.2, 0.3), width: knee * 1.05, height: 3.0),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.12)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.5),
      );
      _crease(canvas, [
        k + Offset(-knee * 0.55, 0.9),
        k + const Offset(0, 2.0),
        k + Offset(knee * 0.55, 0.9),
      ], 0.30);

      final c = (_legAt(78).$1 - _legAt(78).$2) / 2;
      _muscle(canvas, _spindle(s, at(73.6, 0.80), at(87, 0.74), c * 0.36), Muscle.calves);
      _muscle(canvas, _spindle(s, at(74.6, 0.16), at(86, 0.24), c * 0.30), Muscle.calves);
      // Shin.
      _crease(canvas, [
        Offset(s * at(76, 0.46).dx, 76),
        Offset(s * at(84, 0.46).dx, 84),
        Offset(s * at(91, 0.48).dx, 91),
      ], 0.10 + 0.14 * lean);
    });
  }

  void _backMuscles(Canvas canvas) {
    final lean = 0.2 + def * 0.8;
    _both((s) {
      _muscle(
        canvas,
        _blob(s, [
          (_trunk(27) * 0.97, 25.5),
          (_trunk(31) * 0.97, 31.0),
          (_trunk(36) * 0.90, 36.0),
          (waist * 0.50, 41.0),
          (0.7, 42.5),
          (0.9, 34.0),
          (chest * 0.36, 28.8),
        ]),
        Muscle.lats,
      );
      // Shoulder blade.
      _muscle(
        canvas,
        _blob(s, [
          (chest * 0.24, 22.4),
          (chest * 0.80, 21.4),
          (chest * 0.95, 24.0),
          (chest * 0.66, 27.4),
          (chest * 0.30, 28.4),
        ]),
        Muscle.upperBack,
        strength: 0.9,
      );
      _muscle(
        canvas,
        _blob(s, [
          (0.25, 15.0),
          (neck * 0.92, 16.0),
          (shoulder * 0.44, 18.8),
          (shoulder * 0.70, 19.9),
          (chest * 0.42, 23.2),
          (0.9, 31.0),
          (0.25, 32.5),
        ]),
        Muscle.traps,
      );
      _muscle(
        canvas,
        _spindle(
          s,
          shoulderAt + Offset(-delt * 0.35, -1.0),
          _along(shoulderAt, elbowAt, 0.40),
          delt * 0.60,
          -delt * 0.14,
        ),
        Muscle.rearDelts,
      );
      _muscle(
        canvas,
        _spindle(
          s,
          shoulderAt + Offset(delt * 0.15, -1.2),
          _along(shoulderAt, elbowAt, 0.42),
          delt * 0.42,
          delt * 0.56,
        ),
        Muscle.sideDelts,
        strength: 0.85,
      );
      for (final (off, r, end) in const [(0.42, 0.46, 0.80), (-0.42, 0.46, 0.88)]) {
        _muscle(
          canvas,
          _spindle(
            s,
            _along(shoulderAt, elbowAt, 0.34),
            _along(shoulderAt, elbowAt, end),
            arm * r,
            arm * off,
          ),
          Muscle.triceps,
        );
      }
      // Point of the elbow.
      _crease(canvas, [
        Offset(s * (elbowAt.dx - elbow * 0.5), 37.0),
        Offset(s * elbowAt.dx, 37.9),
        Offset(s * (elbowAt.dx + elbow * 0.5), 37.0),
      ], 0.34);
      for (final off in const [0.40, -0.40]) {
        _muscle(
          canvas,
          _spindle(
            s,
            _along(elbowAt, wristAt, 0.02),
            _along(elbowAt, wristAt, 0.68),
            fore * 0.48,
            fore * off,
          ),
          Muscle.forearms,
          strength: 0.7,
        );
      }
      _muscle(
        canvas,
        _spindle(s, const Offset(1.5, 33.5), const Offset(1.7, 45.5), 1.35),
        Muscle.lowerBack,
        strength: 0.9,
        soft: 0.8,
      );
      if (fat > 0.4) {
        _crease(
          canvas,
          [Offset(s * waist * 0.55, 39.5), Offset(s * waist * 0.95, 38.2)],
          (fat - 0.4) * 0.6,
          0.7,
        );
      }

      Offset at(double y, double t) {
        final (o, i) = _legAt(y);
        return Offset(_mix(i, o, t), y);
      }

      final span = (_legAt(60).$1 - _legAt(60).$2) / 2;
      _muscle(canvas, _spindle(s, at(54, 0.72), at(72, 0.84), span * 0.46), Muscle.hamstrings);
      _muscle(canvas, _spindle(s, at(54, 0.32), at(72, 0.18), span * 0.46), Muscle.hamstrings);
      // Back of the knee.
      _crease(canvas, [
        Offset(s * at(72.2, 0.22).dx, 72.0),
        Offset(s * at(72.2, 0.5).dx, 72.6),
        Offset(s * at(72.2, 0.78).dx, 72.0),
      ], 0.34);
      final c = (_legAt(78).$1 - _legAt(78).$2) / 2;
      _muscle(canvas, _spindle(s, at(73, 0.74), at(84.5, 0.68), c * 0.50), Muscle.calves);
      _muscle(canvas, _spindle(s, at(73, 0.26), at(86.5, 0.34), c * 0.52), Muscle.calves);
      _crease(canvas, [Offset(s * at(87, 0.5).dx, 87), Offset(s * at(94, 0.5).dx, 94)], 0.18);
    });
    _crease(
      canvas,
      const [Offset(0, 18), Offset(0, 26), Offset(0, 35), Offset(0, 45)],
      0.25 + 0.30 * lean,
      0.5,
    );
  }

  // ------------------------------------------------------------------ hands

  /// Places hand drawings, made pointing straight down, at the end of an arm.
  Matrix4 _wrist(double side) {
    final d = wristAt - elbowAt;
    return Matrix4.identity()
      ..translateByDouble(side * wristAt.dx, wristAt.dy, 0, 1)
      ..scaleByDouble(side, 1, 1, 1)
      ..rotateZ(-math.atan2(d.dx, d.dy));
  }

  double get _handSize => math.max(wrist, 1.35);

  /// Relaxed: fingers slightly curled, thumb toward the thigh.
  Path _hand(double side) {
    final r = _handSize;
    final thumb = _smooth([
      Offset(-r * 0.60, 0.8),
      Offset(-r * 1.28, 2.8),
      Offset(-r * 1.42, 4.6),
      Offset(-r * 1.05, 4.9),
      Offset(-r * 0.50, 3.8),
    ]);
    final hand = _smooth([
      Offset(-wrist * 0.98, -1.4),
      Offset(-r * 0.98, 1.2),
      Offset(-r * 1.02, 3.4),
      Offset(-r * 0.88, 5.8),
      Offset(-r * 0.50, 7.7),
      Offset(r * 0.10, 8.4),
      Offset(r * 0.68, 7.6),
      Offset(r * 1.04, 5.4),
      Offset(r * 1.10, 2.8),
      Offset(wrist * 0.98, -1.4),
    ]);
    return Path.combine(PathOperation.union, hand, thumb).transform(_wrist(side).storage);
  }

  void _fingers(Canvas canvas) {
    final r = _handSize;
    _both((s) {
      canvas
        ..save()
        ..transform(_wrist(s).storage);
      for (final x in const [-0.45, 0.06, 0.55]) {
        _crease(
          canvas,
          [Offset(r * x, 4.7), Offset(r * (x * 0.95), 6.2), Offset(r * (x * 0.82), 7.6)],
          0.40,
          0.2,
        );
      }
      canvas.restore();
    });
  }

  // ------------------------------------------------------------------- head

  /// Skull to chin. Wider in the jaw for men and as body fat goes up.
  Path _headShape() {
    final jaw = (female ? 2.75 : 3.25) + fat * 0.7;
    final chin = (female ? 1.15 : 1.65) + fat * 0.5;
    final right = [
      const Offset(2.5, 0.35),
      const Offset(4.05, 2.7),
      Offset(head * 0.985, 5.6),
      Offset(head * 0.93 + fat * 0.25, 8.0),
      Offset(jaw, 10.6),
      Offset(chin, 12.75),
    ];
    return _smooth([
      const Offset(0, -0.35),
      ...right,
      Offset(0, 13.2 + fat * 0.25),
      ...right.reversed.map((o) => Offset(-o.dx, o.dy)),
    ]);
  }

  void _head(Canvas canvas) {
    final face = _headShape();

    // The shadow the jaw throws on the neck.
    if (detail) {
      canvas
        ..save()
        ..clipPath(_torso())
        ..drawOval(
          Rect.fromCenter(center: const Offset(0.5, 13.5), width: neck * 2.5, height: 4.4),
          Paint()
            ..color = shade.withValues(alpha: back ? 0.28 : 0.55)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.7),
        )
        ..restore();
    }

    _both((s) {
      final ear = _smooth([
        Offset(s * 4.0, 5.4),
        Offset(s * 4.95, 5.2),
        Offset(s * 4.95, 7.0),
        Offset(s * 4.35, 8.6),
        Offset(s * 3.9, 8.0),
      ]);
      canvas.drawPath(ear, Paint()..color = Color.lerp(skin, shade, 0.20)!);
    });

    _skin(canvas, face);
    if (back) {
      _hairBack(canvas);
      return;
    }
    if (detail) _face(canvas, face);
    if (spec.facialHair > 0) _facialHair(canvas, face);
    _hairFront(canvas, face);
    if (detail && spec.glasses) _glasses(canvas);
  }

  /// Stubble is a shadow of hair on the jaw; a beard is hair, with the lips
  /// left showing.
  void _facialHair(Canvas canvas, Path face) {
    final full = spec.facialHair >= 2;
    final jaw = (female ? 2.75 : 3.25) + fat * 0.7;
    final chin = (female ? 1.15 : 1.65) + fat * 0.5;
    final right = [
      Offset(head * 0.97, 7.2),
      Offset(head * 0.93 + fat * 0.25, 8.4),
      Offset(jaw + (full ? 0.25 : 0), 10.7),
      Offset(chin + (full ? 0.35 : 0), 12.9 + (full ? 0.5 : 0)),
    ];
    // Moustache, then the cheek line back up to the sideburn.
    final inner = [
      const Offset(0.0, 9.65),
      const Offset(1.25, 9.72),
      const Offset(2.0, 10.3),
      const Offset(2.85, 10.05),
      Offset(head * 0.86, 8.7),
    ];
    var shape = _smooth([
      ...inner,
      ...right,
      Offset(0, 13.4 + fat * 0.25 + (full ? 1.0 : 0)),
      ...right.reversed.map((o) => Offset(-o.dx, o.dy)),
      ...inner.reversed.map((o) => Offset(-o.dx, o.dy)),
    ]);
    final mouth = Path()
      ..addOval(Rect.fromCenter(center: const Offset(0, 10.72), width: 3.1, height: 1.15));
    shape = Path.combine(PathOperation.difference, shape, mouth);

    canvas.save();
    // Stubble stays on the skin; a full beard may hang a little below the chin.
    if (!full) canvas.clipPath(face);
    if (full) {
      _hairFill(canvas, shape);
      _strands(canvas, shape, [
        for (var i = 0; i < 7; i++)
          [Offset(-3.0 + i, 10.2), Offset(-2.6 + i * 0.86, 11.8), Offset(-1.8 + i * 0.6, 13.8)],
      ]);
    } else {
      canvas.drawPath(
        shape,
        Paint()
          ..color = Color.lerp(spec.hair, shade, 0.35)!.withValues(alpha: 0.34)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, detail ? 0.3 : 0.15),
      );
    }
    canvas.restore();
  }

  void _glasses(Canvas canvas) {
    final frame = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.3
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF16181C);
    _both((s) {
      final lens = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(s * 1.82, 6.6), width: 2.75, height: 2.0),
        const Radius.circular(0.75),
      );
      canvas
        ..drawRRect(lens, Paint()..color = Colors.white.withValues(alpha: 0.10))
        ..drawRRect(lens, frame)
        ..drawLine(Offset(s * 3.2, 6.25), Offset(s * 4.15, 6.05), frame);
    });
    canvas.drawPath(
      Path()
        ..moveTo(-0.45, 6.4)
        ..quadraticBezierTo(0, 6.0, 0.45, 6.4),
      frame,
    );
  }

  void _face(Canvas canvas, Path face) {
    canvas
      ..save()
      ..clipPath(face);
    Paint soft(double alpha, double blur) => Paint()
      ..color = shade.withValues(alpha: alpha)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur);

    _both((s) {
      // Eye sockets, then cheekbones.
      canvas.drawOval(
        Rect.fromCenter(center: Offset(s * 1.75, 6.35), width: 2.7, height: 1.7),
        soft(0.26, 0.45),
      );
      canvas.drawPath(
        _blob(s, [(3.9, 8.0), (2.5, 9.2), (2.9, 11.2), (4.2, 10.4)]),
        soft(0.16 + 0.20 * def * (1 - fat), 0.6),
      );
    });

    // Nose: the shaded side, the tip and the nostrils.
    canvas.drawPath(
      _smooth([
        const Offset(0.28, 6.3),
        const Offset(0.62, 7.6),
        const Offset(1.0, 9.0),
        const Offset(0.4, 9.2),
        const Offset(0.2, 7.8),
      ]),
      soft(0.36, 0.22),
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(-0.08, 8.5), width: 0.75, height: 0.8),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.20)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.22),
    );
    _both(
      (s) => canvas.drawOval(
        Rect.fromCenter(center: Offset(s * 0.48, 9.22), width: 0.55, height: 0.26),
        soft(0.75, 0.10),
      ),
    );

    _both((s) {
      final c = Offset(s * 1.78, 6.55);
      final eye = _smooth([
        c + Offset(-s * 0.92, 0.12),
        c + Offset(-s * 0.35, -0.42),
        c + Offset(s * 0.40, -0.40),
        c + Offset(s * 0.96, -0.02),
        c + Offset(s * 0.35, 0.36),
        c + Offset(-s * 0.35, 0.40),
      ]);
      canvas
        ..drawPath(eye, Paint()..color = const Color(0xFFF1ECE6))
        ..save()
        ..clipPath(eye)
        ..drawCircle(c, 0.48, Paint()..color = const Color(0xFF4A2F1E))
        ..drawCircle(c, 0.24, Paint()..color = const Color(0xFF0E0A08))
        ..drawCircle(c + const Offset(-0.15, -0.16), 0.11, Paint()..color = Colors.white)
        ..restore();
      // Upper lid, heavier for lashes.
      canvas.drawPath(
        _smooth([
          c + Offset(-s * 0.95, 0.10),
          c + Offset(-s * 0.35, -0.46),
          c + Offset(s * 0.42, -0.44),
          c + Offset(s * 1.04, -0.08),
        ], closed: false),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = female ? 0.28 : 0.20
          ..color = const Color(0xFF20130D).withValues(alpha: 0.85),
      );
      // Brow.
      canvas.drawPath(
        _smooth([
          Offset(s * 0.72, 5.30),
          Offset(s * 1.75, 4.82),
          Offset(s * 2.85, 5.22),
          Offset(s * 1.80, female ? 5.14 : 5.30),
          Offset(s * 0.76, female ? 5.58 : 5.76),
        ]),
        Paint()
          ..color = Color.lerp(spec.hair, const Color(0xFF1A100B), 0.35)!.withValues(alpha: 0.88)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.08),
      );
    });

    // Mouth.
    final lip = Color.lerp(skin, const Color(0xFF8E3A36), female ? 0.55 : 0.36)!;
    canvas
      ..drawPath(
        _smooth(const [
          Offset(-1.45, 10.55),
          Offset(-0.45, 10.18),
          Offset(0, 10.28),
          Offset(0.45, 10.18),
          Offset(1.45, 10.55),
          Offset(0.7, 11.10),
          Offset(0, 11.22),
          Offset(-0.7, 11.10),
        ]),
        Paint()
          ..color = lip
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.06),
      )
      ..drawPath(
        _smooth(const [
          Offset(-1.48, 10.50),
          Offset(-0.5, 10.64),
          Offset(0.5, 10.64),
          Offset(1.48, 10.50),
        ], closed: false),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 0.18
          ..color = shade.withValues(alpha: 0.8),
      )
      ..drawOval(
        Rect.fromCenter(center: const Offset(0, 11.75), width: 1.9, height: 0.5),
        soft(0.28, 0.25),
      )
      ..restore();
  }

  // ------------------------------------------------------------------- hair

  int get _style => spec.hairStyle.abs() % AvatarLook.hairStyles.length;

  void _hairFill(Canvas canvas, Path path) {
    final box = path.getBounds();
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(spec.hair, Colors.white, 0.20)!,
            spec.hair,
            Color.lerp(spec.hair, Colors.black, 0.35)!,
          ],
          stops: const [0, 0.45, 1],
        ).createShader(box),
    );
  }

  void _strands(Canvas canvas, Path clip, List<List<Offset>> lines) {
    if (!detail) return;
    canvas
      ..save()
      ..clipPath(clip);
    for (final (i, l) in lines.indexed) {
      canvas.drawPath(
        _smooth(l, closed: false),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.22
          ..strokeCap = StrokeCap.round
          ..color = (i.isEven ? Colors.white : Colors.black).withValues(
            alpha: i.isEven ? 0.13 : 0.22,
          ),
      );
    }
    canvas.restore();
  }

  /// Hair that falls behind the neck and shoulders, seen from the front.
  void _hairBehind(Canvas canvas) {
    switch (_style) {
      case 3:
        _hairFill(
          canvas,
          _smooth(const [
            Offset(-4.6, 2.5),
            Offset(-5.6, 9),
            Offset(-5.9, 16),
            Offset(-4.6, 21.5),
            Offset(0, 20),
            Offset(4.6, 21.5),
            Offset(5.9, 16),
            Offset(5.6, 9),
            Offset(4.6, 2.5),
          ]),
        );
      case 4:
        _hairFill(
          canvas,
          Path()..addOval(Rect.fromCircle(center: const Offset(0, -2.0), radius: 2.3)),
        );
      case 2:
        _hairFill(
          canvas,
          _smooth(const [
            Offset(3.2, 3),
            Offset(6.0, 5.5),
            Offset(5.8, 12),
            Offset(4.3, 14.5),
            Offset(3.6, 8),
          ]),
        );
    }
  }

  void _hairFront(Canvas canvas, Path face) {
    if (_style == 6) return;
    if (_style == 1) {
      // Buzz cut: a shadow of hair following the skull.
      canvas
        ..save()
        ..clipPath(face)
        ..drawPath(
          _smooth(const [
            Offset(-5, -1.5),
            Offset(5, -1.5),
            Offset(4.6, 5.2),
            Offset(3.7, 4.6),
            Offset(2.9, 2.9),
            Offset(0, 2.4),
            Offset(-2.9, 2.9),
            Offset(-3.7, 4.6),
            Offset(-4.6, 5.2),
          ]),
          Paint()
            ..color = spec.hair.withValues(alpha: 0.82)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.22),
        )
        ..restore();
      return;
    }

    final crop = _style == 0;
    final cap = _style == 5
        ? _smooth(const [
            Offset(-4.7, 5.6),
            Offset(-5.6, 3.2),
            Offset(-5.0, 0.2),
            Offset(-3.2, -1.9),
            Offset(0, -2.7),
            Offset(3.2, -1.9),
            Offset(5.0, 0.2),
            Offset(5.6, 3.2),
            Offset(4.7, 5.6),
            Offset(3.8, 3.8),
            Offset(2.1, 2.9),
            Offset(0.3, 3.3),
            Offset(-2.0, 2.8),
            Offset(-3.8, 3.8),
          ])
        : _smooth([
            Offset(-4.35, crop ? 6.0 : 6.8),
            const Offset(-4.75, 3.2),
            const Offset(-3.6, 0.1),
            Offset(-0.6, crop ? -1.6 : -1.2),
            Offset(2.6, crop ? -1.1 : -0.8),
            const Offset(4.5, 1.6),
            const Offset(4.75, 3.8),
            Offset(4.35, crop ? 6.0 : 6.8),
            const Offset(3.85, 4.4),
            Offset(2.8, crop ? 2.7 : 2.9),
            Offset(crop ? 0.4 : -0.7, crop ? 2.0 : 1.5),
            Offset(-2.6, crop ? 2.8 : 3.2),
            const Offset(-3.85, 4.6),
          ]);

    if (detail) {
      // What the fringe throws on the forehead.
      canvas
        ..save()
        ..clipPath(face)
        ..drawPath(
          cap.shift(const Offset(0.15, 0.55)),
          Paint()
            ..color = shade.withValues(alpha: 0.45)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.35),
        )
        ..restore();
    }
    _hairFill(canvas, cap);
    if (_style == 5) {
      _curls(canvas, cap, const Offset(0, 0.4), 5.2, 3.1);
      return;
    }
    _strands(canvas, cap, [
      for (var i = 0; i < 9; i++)
        [
          Offset(-3.9 + i * 0.95, 4.2 - (i - 4).abs() * -0.1),
          Offset(-2.9 + i * 0.75, 0.9),
          Offset(-1.2 + i * 0.45, -1.4),
        ],
    ]);
  }

  void _hairBack(Canvas canvas) {
    if (_style == 6) return;
    final long = _style == 3;
    final low = switch (_style) {
      1 => 8.6,
      0 => 10.0,
      5 => 10.6,
      _ => 10.8,
    };
    final wide = _style == 5 ? 1.14 : 1.03;
    final cap = long
        ? _smooth(const [
            Offset(0, -1.1),
            Offset(3.6, 0.1),
            Offset(4.8, 3.6),
            Offset(5.4, 10),
            Offset(5.8, 18),
            Offset(4.2, 25),
            Offset(0, 26.5),
            Offset(-4.2, 25),
            Offset(-5.8, 18),
            Offset(-5.4, 10),
            Offset(-4.8, 3.6),
            Offset(-3.6, 0.1),
          ])
        : _smooth([
            const Offset(0, -1.1),
            Offset(3.4 * wide, 0.1),
            Offset(4.55 * wide, 3.4),
            Offset(4.4 * wide, 7.2),
            Offset(3.1, low),
            Offset(0, low + 0.9),
            Offset(-3.1, low),
            Offset(-4.4 * wide, 7.2),
            Offset(-4.55 * wide, 3.4),
            Offset(-3.4 * wide, 0.1),
          ]);
    _hairFill(canvas, cap);
    if (_style == 5) {
      _curls(canvas, cap, const Offset(0, 4.4), 5.2, 6.8);
    } else if (_style != 1) {
      _strands(canvas, cap, [
        for (var i = 0; i < 9; i++)
          [
            Offset(-0.4 + i * 0.1, 0),
            Offset(-3.6 + i * 0.9, 5),
            Offset((-4 + i) * (long ? 1.2 : 0.7), long ? 24 : low),
          ],
      ]);
    }
    if (_style == 2) {
      final tail = _smooth(const [
        Offset(-0.9, 4.6),
        Offset(0.9, 4.6),
        Offset(1.9, 9),
        Offset(1.5, 17),
        Offset(0, 21),
        Offset(-1.5, 17),
        Offset(-1.9, 9),
      ]);
      _hairFill(canvas, tail);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: const Offset(0, 5.1), width: 2.2, height: 1.0),
          const Radius.circular(0.5),
        ),
        Paint()..color = accent,
      );
    } else if (_style == 4) {
      _hairFill(
        canvas,
        Path()..addOval(Rect.fromCircle(center: const Offset(0, 0.4), radius: 2.5)),
      );
    }
  }

  void _curls(Canvas canvas, Path clip, Offset c, double rx, double ry) {
    final r = math.Random(7);
    canvas
      ..save()
      ..clipPath(clip);
    for (var i = 0; i < 46; i++) {
      final a = r.nextDouble() * math.pi * 2;
      final d = math.sqrt(r.nextDouble());
      final at = c + Offset(math.cos(a) * rx * d, math.sin(a) * ry * d);
      canvas.drawArc(
        Rect.fromCircle(center: at, radius: 0.62 + r.nextDouble() * 0.3),
        r.nextDouble() * 6,
        3.6,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.3
          ..strokeCap = StrokeCap.round
          ..color = (i.isEven ? Colors.white : Colors.black).withValues(
            alpha: i.isEven ? 0.15 : 0.35,
          ),
      );
    }
    canvas.restore();
  }

  // ---------------------------------------------------------------- clothes

  static const _band = 43.4;

  void _clothes(Canvas canvas, Path body) {
    const hem = 60.0;
    final (hemOut, hemIn) = _legAt(hem);
    final side = [
      Offset(_trunk(_band) + 0.15, _band),
      Offset(_trunk(48.5) + 0.45, 48.5),
      Offset(math.max(_trunk(53), _legAt(55).$1) + 0.6, 54.0),
      Offset(hemOut + 0.95, hem),
    ];
    final shorts = Path()..moveTo(-side.first.dx, _band);
    shorts.lineTo(side.first.dx, _band);
    shorts
      ..quadraticBezierTo(side[1].dx, 46.0, side[1].dx, 48.5)
      ..cubicTo(side[1].dx + 0.2, 51.5, side[2].dx, 53, side[3].dx, side[3].dy)
      ..quadraticBezierTo((hemOut + hemIn) / 2, hem + 0.9, math.max(0.2, hemIn - 0.45), hem - 0.1)
      ..lineTo(0.05, 55.6)
      ..lineTo(-0.05, 55.6)
      ..lineTo(-math.max(0.2, hemIn - 0.45), hem - 0.1)
      ..quadraticBezierTo(-(hemOut + hemIn) / 2, hem + 0.9, -side[3].dx, side[3].dy)
      ..cubicTo(-side[2].dx, 53, -side[1].dx - 0.2, 51.5, -side[1].dx, 48.5)
      ..quadraticBezierTo(-side[1].dx, 46.0, -side.first.dx, _band)
      ..close();

    _fabric(canvas, shorts, const Color(0xFF3A3D45));
    canvas
      ..save()
      ..clipPath(shorts);
    if (detail) {
      final fold = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.5
        ..strokeCap = StrokeCap.round
        ..color = Colors.black.withValues(alpha: 0.26)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.3);
      canvas.drawLine(const Offset(0, 47.5), const Offset(0, 56), fold);
      _both((s) {
        canvas
          ..drawLine(Offset(s * 0.7, 53.0), Offset(s * hip * 0.34, 51.6), fold)
          ..drawLine(Offset(s * hip * 0.58, 59.8), Offset(s * hip * 0.52, 56.6), fold);
        // Stripe down the side seam.
        canvas.drawPath(
          _smooth([
            Offset(s * (side[1].dx - 0.9), 45.4),
            Offset(s * (side[1].dx - 0.5), 50),
            Offset(s * (side[3].dx - 0.8), 60.5),
          ], closed: false),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.75
            ..color = accent,
        );
      });
      if (back) {
        // The seat, shaded under each side.
        _both(
          (s) => canvas.drawPath(
            _smooth([
              Offset(s * 0.7, 52.6),
              Offset(s * hip * 0.48, 53.9),
              Offset(s * hip * 0.86, 52.2),
            ], closed: false),
            fold..strokeWidth = 0.9,
          ),
        );
        if (showTraining && (spec.fresh[Muscle.glutes] ?? 0) > 0.03) {
          _both(
            (s) => canvas.drawOval(
              Rect.fromCenter(center: Offset(s * hip * 0.5, 49.6), width: hip * 0.8, height: 7),
              Paint()
                ..color = AppColors.pink.withValues(alpha: 0.22 + 0.5 * spec.fresh[Muscle.glutes]!)
                ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.8),
            ),
          );
        }
      }
    }
    // Waistband.
    canvas
      ..drawRect(
        Rect.fromLTRB(-waist * 2 - hip, _band, waist * 2 + hip, _band + 1.7),
        Paint()..color = const Color(0xFF23252B),
      )
      ..restore();

    if (!female) return;

    // Sports top, cut from the body's own outline so it always fits.
    final top = back
        ? _smooth([
            Offset(-shoulder * 0.50, 18.0),
            Offset(-chest * 0.34, 22.2),
            const Offset(0, 23.0),
            Offset(chest * 0.34, 22.2),
            Offset(shoulder * 0.50, 18.0),
            Offset(shoulder * 0.66, 18.6),
            Offset(chest * 0.66, 24.2),
            Offset(chest * 1.1, 27.2),
            Offset(chest * 1.1, 31.2),
            const Offset(0, 31.8),
            Offset(-chest * 1.1, 31.2),
            Offset(-chest * 1.1, 27.2),
            Offset(-chest * 0.66, 24.2),
            Offset(-shoulder * 0.66, 18.6),
          ])
        : _smooth([
            Offset(-shoulder * 0.46, 17.8),
            Offset(-chest * 0.42, 21.6),
            const Offset(0, 24.4),
            Offset(chest * 0.42, 21.6),
            Offset(shoulder * 0.46, 17.8),
            Offset(shoulder * 0.64, 18.4),
            Offset(chest * 0.76, 22.2),
            Offset(chest * 1.12, 25.8),
            Offset(chest * 1.12, 31.4),
            const Offset(0, 32.2),
            Offset(-chest * 1.12, 31.4),
            Offset(-chest * 1.12, 25.8),
            Offset(-chest * 0.76, 22.2),
            Offset(-shoulder * 0.64, 18.4),
          ]);
    final trunk = Path.combine(PathOperation.intersect, top, _torso());
    _fabric(canvas, trunk, Color.lerp(accent, Colors.black, 0.12)!);
    if (detail && !back) {
      canvas
        ..save()
        ..clipPath(trunk);
      _both((s) {
        final cup = Rect.fromCenter(
          center: Offset(s * chest * 0.47, 26.6),
          width: chest * 0.86,
          height: 7.2 + fat,
        );
        canvas.drawOval(
          cup,
          Paint()
            ..shader = RadialGradient(
              center: const Alignment(-0.3, -0.4),
              colors: [Colors.white.withValues(alpha: 0.30), Colors.white.withValues(alpha: 0)],
            ).createShader(cup),
        );
        canvas.drawArc(
          cup,
          0.25,
          math.pi - 0.5,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.8
            ..color = Colors.black.withValues(alpha: 0.30)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.45),
        );
      });
      canvas.restore();
    }
  }

  void _fabric(Canvas canvas, Path path, Color color) {
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(color, Colors.white, 0.12)!, Color.lerp(color, Colors.black, 0.22)!],
        ).createShader(path.getBounds()),
    );
    if (!detail) return;
    canvas
      ..save()
      ..clipPath(path);
    _innerShadow(canvas, path, const Offset(-0.9, -0.2), Colors.black.withValues(alpha: 0.45), 0.8);
    canvas.restore();
  }

  void _shoe(Canvas canvas, double s) {
    final c = s * ankleC;
    final r = math.max(ankle, 1.7);
    // Sock.
    canvas.drawPath(
      _smooth([
        Offset(c - r * 1.04, 92.4),
        Offset(c + r * 1.04, 92.4),
        Offset(c + r * 1.10, 96.0),
        Offset(c - r * 1.10, 96.0),
      ]),
      Paint()..color = const Color(0xFFE4E4E6),
    );
    // Toes point slightly out.
    final shoe = _smooth([
      Offset(c - r * 1.15, 95.2),
      Offset(c + r * 1.15, 95.2),
      Offset(c + r * (s > 0 ? 1.75 : 1.30), 97.6),
      Offset(c + r * (s > 0 ? 1.70 : 1.22), 99.5),
      Offset(c - r * (s > 0 ? 1.22 : 1.70), 99.5),
      Offset(c - r * (s > 0 ? 1.30 : 1.75), 97.6),
    ]);
    _fabric(canvas, shoe, const Color(0xFF4A4D56));
    canvas
      ..save()
      ..clipPath(shoe)
      ..drawRect(Rect.fromLTRB(c - 8, 98.7, c + 8, 101), Paint()..color = const Color(0xFFF2F2F2));
    if (detail && !back) {
      final lace = Paint()
        ..color = accent
        ..strokeWidth = 0.32
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 3; i++) {
        final y = 95.9 + i * 0.75;
        canvas.drawLine(Offset(c - r * 0.5, y), Offset(c + r * 0.5, y), lace);
      }
    }
    canvas.restore();
  }

  // ------------------------------------------------------------------- gear

  void _gear(Canvas canvas) {
    // Headband: a seven-day streak.
    if (spec.hasBand) {
      final band = _smooth([
        const Offset(-4.7, 3.5),
        Offset(0, back ? 3.9 : 2.5),
        const Offset(4.7, 3.5),
        const Offset(4.65, 4.9),
        Offset(0, back ? 5.3 : 4.0),
        const Offset(-4.65, 4.9),
      ]);
      _fabric(canvas, band, AppColors.pink);
    }

    // Lifting belt: Athlete and up.
    if (spec.hasBelt) {
      final y0 = back ? 37.6 : 38.8;
      final belt = Path()
        ..moveTo(-_trunk(y0) - 0.3, y0)
        ..quadraticBezierTo(0, y0 + 0.8, _trunk(y0) + 0.3, y0)
        ..lineTo(_trunk(43) + 0.3, 43.0)
        ..quadraticBezierTo(0, 43.9, -_trunk(43) - 0.3, 43.0)
        ..close();
      _fabric(canvas, belt, const Color(0xFF6E4528));
      if (!back) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: const Offset(0, 41.4), width: 2.6, height: 3.2),
            const Radius.circular(0.5),
          ),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.6
            ..color = const Color(0xFFD8D8DC),
        );
      }
    }

    // Wrist wraps: Beast and up.
    if (spec.hasWraps) {
      _both((s) {
        Offset m(Offset o) => Offset(s * o.dx, o.dy);
        _fabric(
          canvas,
          _tube(
            [m(_along(elbowAt, wristAt, 0.80)), m(_along(elbowAt, wristAt, 0.9)), m(wristAt)],
            [wrist * 1.22, wrist * 1.16, wrist * 1.14],
          ),
          accent,
        );
      });
    }
  }

  // ------------------------------------------------------------------ paths

  /// A limb: a smooth tube of varying half-width around a spine.
  static Path _tube(List<Offset> spine, List<double> widths) {
    final left = <Offset>[];
    final right = <Offset>[];
    for (var i = 0; i < spine.length; i++) {
      final t = spine[math.min(spine.length - 1, i + 1)] - spine[math.max(0, i - 1)];
      final n = Offset(-t.dy, t.dx) / math.max(t.distance, 0.001) * widths[i];
      left.add(spine[i] + n);
      right.add(spine[i] - n);
    }
    return _smooth([...left, ...right.reversed]);
  }

  /// Catmull-Rom through [pts], emitted as cubic beziers.
  static Path _smooth(List<Offset> pts, {bool closed = true}) {
    final n = pts.length;
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    if (n < 3) {
      for (final o in pts.skip(1)) {
        path.lineTo(o.dx, o.dy);
      }
      return path;
    }
    Offset at(int i) => closed ? pts[(i % n + n) % n] : pts[i.clamp(0, n - 1)];
    for (var i = 0; i < (closed ? n : n - 1); i++) {
      final p1 = at(i), p2 = at(i + 1);
      final c1 = p1 + (p2 - at(i - 1)) / 6;
      final c2 = p2 - (at(i + 2) - p1) / 6;
      path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
    }
    if (closed) path.close();
    return path;
  }
}
