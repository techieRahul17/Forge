part of 'exercise_demo.dart';

// =============================================================================
// The person in every demo.
//
// Drawn on the same skeleton the poses move, but as a body rather than sticks:
// each limb is an outline that tapers and bulges where the muscle is, the
// torso has a chest, a back and glutes, and the head is a profile. They wear a
// tank top, shorts and trainers. The muscles an exercise trains glow through,
// in the place that muscle actually is.
//
// Sizes are in body units (standing height about 0.9, so 0.1 is roughly 20 cm).
// =============================================================================

/// A Gaussian bump along a segment: where a muscle belly sits and how big it is.
typedef _Bump = (double at, double amp, double spread);

double _width(double t, double r0, double r1, [List<_Bump> bumps = const []]) {
  var w = r0 + (r1 - r0) * t.clamp(0.0, 1.0);
  for (final (at, amp, spread) in bumps) {
    final x = (t - at) / spread;
    w += amp * math.exp(-x * x);
  }
  return w;
}

/// Piecewise-linear lookup in a (t, value) table.
double _table(double t, List<(double, double)> rows) {
  if (t <= rows.first.$1) return rows.first.$2;
  for (var i = 1; i < rows.length; i++) {
    final (t1, v1) = rows[i];
    if (t <= t1) {
      final (t0, v0) = rows[i - 1];
      return v0 + (v1 - v0) * (t - t0) / (t1 - t0);
    }
  }
  return rows.last.$2;
}

/// A closed shape through [pts], rounded by putting the corners on quadratic
/// curves between edge midpoints.
Path _smooth(List<Offset> pts) {
  final path = Path();
  if (pts.length < 3) return path;
  Offset mid(Offset a, Offset b) => (a + b) / 2;
  final start = mid(pts.last, pts.first);
  path.moveTo(start.dx, start.dy);
  for (var i = 0; i < pts.length; i++) {
    final p = pts[i];
    final m = mid(p, pts[(i + 1) % pts.length]);
    path.quadraticBezierTo(p.dx, p.dy, m.dx, m.dy);
  }
  return path..close();
}

/// One body part from [a] to [b], [front] and [back] giving its half-width at
/// each point along it (0 at [a], 1 at [b]).
class _Seg {
  _Seg(this.a, this.b, this.front, this.back, {bool torso = false, this.from = 0, this.to = 1}) {
    final v = b - a;
    len = v.distance;
    d = len < 1e-6 ? const Offset(0, 1) : v / len;
    // A hanging limb's front faces +x, like the figure; a torso's front is
    // its chest.
    n = torso ? Offset(-d.dy, d.dx) : Offset(d.dy, -d.dx);
  }

  final Offset a, b;
  final double Function(double t) front, back;

  /// How far past the joints the outline runs, so parts overlap at joints.
  final double from, to;
  late final double len;
  late final Offset d, n;

  Offset at(double t) => a + d * (len * t);

  static const _steps = 14;

  List<double> _ts(double t0, double t1) => [
    for (var i = 0; i <= _steps; i++) t0 + (t1 - t0) * i / _steps,
  ];

  Path outline() {
    final ts = _ts(from, to);
    // Rounded ends: one point past each end on the centre line.
    final capA = at(from) - d * ((front(from) + back(from)) * 0.45);
    final capB = at(to) + d * ((front(to) + back(to)) * 0.45);
    return _smooth([
      capA,
      for (final t in ts) at(t) + n * front(t),
      capB,
      for (final t in ts.reversed) at(t) - n * back(t),
    ]);
  }

  /// A muscle belly between [t0] and [t1]: widest in the middle, thin at the
  /// ends, on one [side] (1 front, -1 back, 0 across the whole part).
  Path belly(double t0, double t1, {int side = 0}) {
    final ts = _ts(t0, t1);
    double k(double t) {
      final x = ((t - t0) / (t1 - t0)).clamp(0.0, 1.0);
      return 0.25 + 0.85 * math.pow(math.sin(math.pi * x), 0.7);
    }

    Offset frontEdge(double t) => at(t) + n * (front(t) * k(t));
    Offset backEdge(double t) => at(t) - n * (back(t) * k(t));
    final outer = side >= 0
        ? [for (final t in ts) frontEdge(t)]
        : [for (final t in ts) at(t) - n * (back(t) * 0.05)];
    final inner = side <= 0
        ? [for (final t in ts) backEdge(t)]
        : [for (final t in ts) at(t) + n * (front(t) * 0.05)];
    return _smooth([...outer, ...inner.reversed]);
  }

  /// The part of the outline between [t0] and [t1] on one [side]: 1 the front
  /// half, -1 the back half, 0 both. Used for muscles, clothes and shade.
  Path band(double t0, double t1, {int side = 0, double inset = 0}) {
    final ts = _ts(t0, t1);
    Offset edge(double t, int s) =>
        at(t) + n * (s > 0 ? front(t) + 0.02 : -(back(t) + 0.02)) * (1 - inset);
    final outer = side >= 0 ? [for (final t in ts) edge(t, 1)] : [for (final t in ts) at(t)];
    final inner = side <= 0 ? [for (final t in ts) edge(t, -1)] : [for (final t in ts) at(t)];
    return _smooth([...outer, ...inner.reversed]);
  }
}

/// What a person in a demo looks like, and which muscles light up.
class _Look {
  _Look({required this.dark, required this.accent, required this.levels});

  final bool dark;
  final Color accent;
  final Map<Muscle, int> levels;

  static const skin = Color(0xFFC98F6B);
  static const hair = Color(0xFF221812);
  Color get shirt => dark ? const Color(0xFF4A4C55) : const Color(0xFF3B3D46);
  Color get shorts => dark ? const Color(0xFF26272D) : const Color(0xFF1E1F24);
  static const shoe = Color(0xFFEDEDED);
  static const sole = Color(0xFF8C8C8C);

  /// The far side of the body is in shade.
  Color shade(Color c, bool far) => far ? Color.lerp(c, Colors.black, 0.32)! : c;

  /// How strongly [m] shows: 0 not trained, 1 helping, 2 the main mover.
  int level(Muscle m) => levels[m] ?? 0;

  Paint glow(int lvl, {bool far = false}) {
    final a = (lvl == 2 ? 0.92 : 0.5) * (far ? 0.65 : 1);
    return Paint()
      ..color = accent.withValues(alpha: a)
      // Soft edges, so it reads as the muscle working rather than paint.
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.006);
  }
}

/// Paints the body of one frame.
class _BodyPainter {
  _BodyPainter(this.canvas, this.s, this.look, {required this.front});

  final Canvas canvas;
  final _Skeleton s;
  final _Look look;
  final bool front;

  // ---- parts ----

  _Seg _thigh(Offset hip, Offset knee) => _Seg(
    hip,
    knee,
    (t) => _width(t, 0.05, 0.03, const [(0.4, 0.011, 0.24)]),
    (t) => _width(t, 0.052, 0.03, const [(0.3, 0.009, 0.25)]),
    from: -0.12,
    to: 1.04,
  );

  _Seg _shin(Offset knee, Offset ankle) => _Seg(
    knee,
    ankle,
    (t) => _width(t, 0.029, 0.017, const [(0.2, 0.004, 0.2)]),
    (t) => _width(t, 0.029, 0.016, const [(0.3, 0.016, 0.17)]),
    from: -0.04,
    to: 1.02,
  );

  _Seg _upperArm(Offset sh, Offset el) => _Seg(
    sh,
    el,
    (t) => _width(t, 0.031, 0.021, const [(0.55, 0.008, 0.2), (0.08, 0.01, 0.14)]),
    (t) => _width(t, 0.031, 0.021, const [(0.4, 0.011, 0.22), (0.08, 0.01, 0.14)]),
    from: -0.1,
    to: 1.04,
  );

  _Seg _forearm(Offset el, Offset hand) => _Seg(
    el,
    hand,
    (t) => _width(t, 0.023, 0.014, const [(0.25, 0.006, 0.2)]),
    (t) => _width(t, 0.023, 0.014, const [(0.25, 0.005, 0.2)]),
    from: -0.04,
    to: 1.0,
  );

  // Half-widths of the torso from below the hips (crotch, t < 0) to the
  // shoulders (t = 1) and the base of the neck.
  static const _sideFront = [
    (-0.16, 0.026),
    (0.0, 0.05),
    (0.2, 0.051),
    (0.45, 0.045),
    (0.62, 0.053),
    (0.8, 0.064),
    (0.95, 0.054),
    (1.07, 0.028),
  ];
  static const _sideBack = [
    (-0.16, 0.036),
    (-0.02, 0.07), // glutes
    (0.18, 0.061),
    (0.42, 0.045), // small of the back
    (0.65, 0.053),
    (0.85, 0.06),
    (0.98, 0.055),
    (1.07, 0.03),
  ];
  static const _frontWidth = [
    (-0.16, 0.05),
    (0.0, 0.088),
    (0.25, 0.08),
    (0.45, 0.072),
    (0.7, 0.09),
    (0.9, 0.108),
    (1.0, 0.1),
    (1.07, 0.04),
  ];

  _Seg _torso() => front
      ? _Seg(
          s.hip,
          s.shoulder,
          (t) => _table(t, _frontWidth),
          (t) => _table(t, _frontWidth),
          torso: true,
          from: -0.16,
          to: 1.07,
        )
      : _Seg(
          s.hip,
          s.shoulder,
          (t) => _table(t, _sideFront),
          (t) => _table(t, _sideBack),
          torso: true,
          from: -0.16,
          to: 1.07,
        );

  // ---- drawing helpers ----

  /// Fills [seg] with [base], shades its back, then runs [inside] clipped to
  /// it for clothes and muscles.
  void _part(_Seg seg, Color base, {required bool far, void Function(_Seg seg)? inside}) {
    final outline = seg.outline();
    canvas.drawPath(outline, Paint()..color = look.shade(base, far));
    canvas.save();
    canvas.clipPath(outline);
    inside?.call(seg);
    // Light from the front: the back edge sits a little in shadow and the
    // front edge catches a little light, which gives the part its roundness.
    canvas.drawPath(
      seg.band(seg.from, seg.to, side: -1, inset: 0.45),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.16)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.008),
    );
    canvas.drawPath(
      seg.band(seg.from, seg.to, side: 1, inset: 0.62),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.07)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.006),
    );
    canvas.restore();
  }

  void _muscle(_Seg seg, Muscle m, double t0, double t1, {int side = 0, bool far = false}) {
    final lvl = look.level(m);
    if (lvl == 0) return;
    canvas.drawPath(seg.belly(t0, t1, side: front ? 0 : side), look.glow(lvl, far: far));
  }

  // ---- body parts ----

  void leg(Offset hip, Offset knee, Offset ankle, Offset toe, {required bool far}) {
    _part(
      _shin(knee, ankle),
      _Look.skin,
      far: far,
      inside: (seg) => _muscle(seg, Muscle.calves, 0.05, 0.65, side: -1, far: far),
    );
    _part(
      _thigh(hip, knee),
      _Look.skin,
      far: far,
      inside: (seg) {
        _muscle(seg, Muscle.quads, 0.0, 0.95, side: 1, far: far);
        _muscle(seg, Muscle.hamstrings, 0.05, 0.9, side: -1, far: far);
        _muscle(seg, Muscle.adductors, 0.0, 0.55, far: far);
        // Shorts down to mid-thigh, drawn over the muscle so it reads as
        // glowing through the fabric.
        canvas.drawPath(
          seg.band(-0.3, 0.46),
          Paint()..color = look.shade(look.shorts, far).withValues(alpha: 0.9),
        );
        _muscle(seg, Muscle.quads, 0.1, 0.46, side: 1, far: far);
        _muscle(seg, Muscle.hamstrings, 0.1, 0.46, side: -1, far: far);
      },
    );
    _shoe(ankle, toe, far: far);
  }

  void _shoe(Offset ankle, Offset toe, {required bool far}) {
    if (front) {
      final r = Rect.fromCenter(center: ankle + const Offset(0, -0.012), width: 0.05, height: 0.03);
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(0.012)),
        Paint()..color = look.shade(_Look.shoe, far),
      );
      return;
    }
    final v = toe - ankle;
    final angle = math.atan2(v.dy, v.dx);
    canvas.save();
    canvas.translate(ankle.dx, ankle.dy);
    canvas.rotate(angle);
    // Toward the shin is -y in this frame: the shoe sits on top of the sole line.
    final upper = RRect.fromLTRBAndCorners(
      -0.03,
      -0.036,
      v.distance + 0.012,
      0.003,
      topLeft: const Radius.circular(0.016),
      topRight: const Radius.circular(0.022),
      bottomLeft: const Radius.circular(0.006),
      bottomRight: const Radius.circular(0.01),
    );
    canvas.drawRRect(upper, Paint()..color = look.shade(_Look.shoe, far));
    canvas.drawRRect(
      RRect.fromLTRBR(-0.03, -0.006, v.distance + 0.012, 0.004, const Radius.circular(0.004)),
      Paint()..color = look.shade(_Look.sole, far),
    );
    canvas.restore();
  }

  void arm(Offset sh, Offset el, Offset hand, {required bool far}) {
    _part(
      _forearm(el, hand),
      _Look.skin,
      far: far,
      inside: (seg) => _muscle(seg, Muscle.forearms, 0.0, 0.7, far: far),
    );
    _part(
      _upperArm(sh, el),
      _Look.skin,
      far: far,
      inside: (seg) {
        _muscle(seg, Muscle.biceps, 0.2, 0.9, side: 1, far: far);
        _muscle(seg, Muscle.triceps, 0.1, 0.9, side: -1, far: far);
        _muscle(seg, Muscle.frontDelts, -0.15, 0.3, side: 1, far: far);
        _muscle(seg, Muscle.rearDelts, -0.15, 0.3, side: -1, far: far);
        _muscle(seg, Muscle.sideDelts, -0.15, 0.28, far: far);
      },
    );
    // A loose fist, along the forearm.
    final v = hand - el;
    final dir = v.distance < 1e-6 ? const Offset(0, 1) : v / v.distance;
    canvas.drawOval(
      Rect.fromCenter(center: hand + dir * 0.012, width: 0.042, height: 0.042),
      Paint()..color = look.shade(_Look.skin, far),
    );
  }

  void torso() {
    final seg = _torso();
    _part(
      seg,
      _Look.skin,
      far: false,
      inside: (seg) {
        // Tank top from the waistband up; shorts below it.
        canvas.drawPath(seg.band(0.1, 1.3), Paint()..color = look.shirt);
        canvas.drawPath(seg.band(-0.4, 0.12), Paint()..color = look.shorts);
        // A tank top shows the shoulders and the top of the chest.
        if (!front) {
          canvas.drawPath(seg.band(0.94, 1.3, side: 1), Paint()..color = _Look.skin);
        }
        if (front) {
          _muscle(seg, Muscle.chest, 0.62, 0.95);
          _muscle(seg, Muscle.abs, 0.12, 0.58);
          _muscle(seg, Muscle.obliques, 0.15, 0.5);
          _muscle(seg, Muscle.traps, 0.92, 1.1);
          _muscle(seg, Muscle.lats, 0.45, 0.85);
          _muscle(seg, Muscle.hipFlexors, -0.1, 0.12);
        } else {
          _muscle(seg, Muscle.chest, 0.6, 0.94, side: 1);
          _muscle(seg, Muscle.abs, 0.1, 0.56, side: 1);
          _muscle(seg, Muscle.hipFlexors, -0.12, 0.14, side: 1);
          _muscle(seg, Muscle.obliques, 0.14, 0.52);
          _muscle(seg, Muscle.lats, 0.42, 0.86, side: -1);
          _muscle(seg, Muscle.upperBack, 0.68, 1.0, side: -1);
          _muscle(seg, Muscle.traps, 0.9, 1.1, side: -1);
          _muscle(seg, Muscle.lowerBack, 0.12, 0.46, side: -1);
          _muscle(seg, Muscle.glutes, -0.16, 0.2, side: -1);
        }
        if (front) {
          // Lower back and glutes are out of sight from the front; show them
          // faintly at the sides so the demo still says what they work.
          _muscle(seg, Muscle.glutes, -0.16, 0.12);
        }
      },
    );
  }

  void head() {
    final up = s.head - s.shoulder;
    final u = up.distance < 1e-6 ? const Offset(0, -1) : up / up.distance;
    final n = Offset(-u.dy, u.dx); // the way the face points
    final c = s.head;
    const r = _L.head * 0.92;

    // Neck.
    _part(
      _Seg(
        s.shoulder - u * 0.01,
        c - u * (r * 0.4),
        (t) => 0.024,
        (t) => 0.026,
        from: -0.2,
        to: 1.1,
      ),
      _Look.skin,
      far: false,
      inside: (seg) => _muscle(seg, Muscle.traps, -0.2, 0.5, side: -1),
    );

    final skin = Paint()..color = _Look.skin;
    if (front) {
      final face = Rect.fromCenter(center: c, width: r * 1.7, height: r * 2.15);
      canvas.drawOval(face, skin);
      // Ears.
      for (final sgn in [-1.0, 1.0]) {
        canvas.drawOval(
          Rect.fromCenter(center: c + Offset(sgn * r * 0.86, 0.004), width: 0.018, height: 0.03),
          skin,
        );
      }
      canvas.save();
      canvas.clipRect(
        Rect.fromLTRB(c.dx - r * 1.2, c.dy - r * 1.3, c.dx + r * 1.2, c.dy - r * 0.35),
      );
      canvas.drawOval(face.inflate(0.006), Paint()..color = _Look.hair);
      canvas.restore();
      return;
    }

    // Profile: skull, jaw down to the chin, a nose, an ear and short hair.
    final skull = Path()..addOval(Rect.fromCircle(center: c, radius: r));
    final jaw = _smooth([
      c - n * (r * 0.55) + u * (r * 0.1),
      c + n * (r * 0.75) + u * (r * 0.2),
      c + n * (r * 1.02) - u * (r * 0.05), // nose bridge
      c + n * (r * 1.16) - u * (r * 0.3), // nose tip
      c + n * (r * 0.95) - u * (r * 0.45),
      c + n * (r * 0.92) - u * (r * 0.78), // chin
      c + n * (r * 0.55) - u * (r * 1.02),
      c - n * (r * 0.1) - u * (r * 0.92), // jaw angle
      c - n * (r * 0.45) - u * (r * 0.5),
    ]);
    canvas.drawPath(Path.combine(PathOperation.union, skull, jaw), skin);

    // Hair over the top and back of the head, hairline above the brow.
    canvas.save();
    canvas.clipPath(
      _smooth([
        c + n * (r * 0.9) + u * (r * 0.42),
        c + n * (r * 0.2) + u * (r * 1.6),
        c - n * (r * 1.7) + u * (r * 0.8),
        c - n * (r * 1.6) - u * (r * 0.55),
        c - n * (r * 0.55) - u * (r * 0.25),
        c + n * (r * 0.1) + u * (r * 0.3),
      ]),
    );
    canvas.drawCircle(c, r + 0.008, Paint()..color = _Look.hair);
    canvas.restore();

    // Ear and eye.
    canvas.drawOval(
      Rect.fromCenter(center: c - n * (r * 0.12) - u * (r * 0.08), width: 0.02, height: 0.026),
      Paint()..color = Color.lerp(_Look.skin, Colors.black, 0.18)!,
    );
    canvas.drawCircle(
      c + n * (r * 0.62) + u * (r * 0.08),
      0.0055,
      Paint()..color = const Color(0xFF1A1A1A),
    );
  }
}
