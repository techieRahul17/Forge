import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../data/models/avatar.dart';
import '../../data/models/user_profile.dart';

/// Display pictures: an athlete's head and shoulders, lit like a gym poster.
///
/// Drawn rather than shipped as images, so they are sharp at any size, cost
/// nothing to download, and can take the user's own skin and hair colours.
/// Until someone picks a photo, this is the face the app shows for them.

enum Cut { buzz, fade, bun, bald, ponytail, topKnot, long, pixie }

enum Beard { none, stubble, full }

enum Gear { none, hood, cap, headphones, headband, shades, towel }

enum Top { tank, tee, hoodie, crop }

class AthleteLook {
  const AthleteLook({
    required this.id,
    required this.name,
    required this.sex,
    required this.cut,
    required this.gear,
    required this.top,
    required this.accent,
    required this.skin,
    required this.hair,
    this.beard = Beard.none,
  });

  final String id;
  final String name;
  final Sex sex;
  final Cut cut;
  final Beard beard;
  final Gear gear;
  final Top top;
  final Color accent;
  final Color skin;
  final Color hair;

  /// The id stored as a profile's display picture.
  String get dpId => '$prefix$id';

  static const prefix = 'athlete:';
  static const _lime = Color(0xFFC6FF00);
  static const _pink = Color(0xFFFF3D8B);
  static const _white = Color(0xFFF2F2F2);

  static const all = <AthleteLook>[
    AthleteLook(
      id: 'grinder',
      name: 'Grinder',
      sex: Sex.male,
      cut: Cut.fade,
      beard: Beard.stubble,
      gear: Gear.hood,
      top: Top.hoodie,
      accent: _lime,
      skin: Color(0xFFB57A4D),
      hair: Color(0xFF1E1712),
    ),
    AthleteLook(
      id: 'warlord',
      name: 'Warlord',
      sex: Sex.male,
      cut: Cut.bald,
      beard: Beard.full,
      gear: Gear.shades,
      top: Top.tank,
      accent: _pink,
      skin: Color(0xFFD9A57A),
      hair: Color(0xFF2B2119),
    ),
    AthleteLook(
      id: 'ironside',
      name: 'Ironside',
      sex: Sex.male,
      cut: Cut.buzz,
      beard: Beard.full,
      gear: Gear.cap,
      top: Top.tank,
      accent: _lime,
      skin: Color(0xFF8D5524),
      hair: Color(0xFF15100C),
    ),
    AthleteLook(
      id: 'apex',
      name: 'Apex',
      sex: Sex.male,
      cut: Cut.fade,
      beard: Beard.stubble,
      gear: Gear.headphones,
      top: Top.tee,
      accent: _pink,
      skin: Color(0xFFEFC8A6),
      hair: Color(0xFF3A2A1C),
    ),
    AthleteLook(
      id: 'titan',
      name: 'Titan',
      sex: Sex.male,
      cut: Cut.topKnot,
      beard: Beard.full,
      gear: Gear.headband,
      top: Top.tank,
      accent: _white,
      skin: Color(0xFFC98F6B),
      hair: Color(0xFF221812),
    ),
    AthleteLook(
      id: 'stoic',
      name: 'Stoic',
      sex: Sex.male,
      cut: Cut.buzz,
      gear: Gear.towel,
      top: Top.tank,
      accent: _lime,
      skin: Color(0xFF5C3317),
      hair: Color(0xFF0F0B08),
    ),
    AthleteLook(
      id: 'valkyrie',
      name: 'Valkyrie',
      sex: Sex.female,
      cut: Cut.ponytail,
      gear: Gear.headband,
      top: Top.crop,
      accent: _pink,
      skin: Color(0xFFEFC8A6),
      hair: Color(0xFF6B4423),
    ),
    AthleteLook(
      id: 'phantom',
      name: 'Phantom',
      sex: Sex.female,
      cut: Cut.long,
      gear: Gear.hood,
      top: Top.hoodie,
      accent: _lime,
      skin: Color(0xFFB57A4D),
      hair: Color(0xFF1E1712),
    ),
    AthleteLook(
      id: 'vanta',
      name: 'Vanta',
      sex: Sex.female,
      cut: Cut.bun,
      gear: Gear.headphones,
      top: Top.crop,
      accent: _lime,
      skin: Color(0xFF8D5524),
      hair: Color(0xFF15100C),
    ),
    AthleteLook(
      id: 'blaze',
      name: 'Blaze',
      sex: Sex.female,
      cut: Cut.long,
      gear: Gear.shades,
      top: Top.tank,
      accent: _pink,
      skin: Color(0xFFD9A57A),
      hair: Color(0xFF9B2C2C),
    ),
    AthleteLook(
      id: 'focus',
      name: 'Focus',
      sex: Sex.female,
      cut: Cut.ponytail,
      gear: Gear.cap,
      top: Top.crop,
      accent: _white,
      skin: Color(0xFFF7D9C4),
      hair: Color(0xFFC89F5A),
    ),
    AthleteLook(
      id: 'storm',
      name: 'Storm',
      sex: Sex.female,
      cut: Cut.pixie,
      gear: Gear.towel,
      top: Top.tank,
      accent: _pink,
      skin: Color(0xFF5C3317),
      hair: Color(0xFF0F0B08),
    ),
  ];

  static AthleteLook? byDpId(String dpId) {
    if (!dpId.startsWith(prefix)) return null;
    final id = dpId.substring(prefix.length);
    for (final l in all) {
      if (l.id == id) return l;
    }
    return null;
  }

  /// A steady pick for someone with no picture: the same seed, the same face.
  static AthleteLook forSeed(int seed, {Sex? sex}) {
    final pool = sex == null ? all : all.where((l) => l.sex == sex).toList();
    return pool[(seed * 2654435761).abs() % pool.length];
  }

  AthleteLook copyWith({Color? skin, Color? hair, Beard? beard, Color? accent}) => AthleteLook(
    id: id,
    name: name,
    sex: sex,
    cut: cut,
    gear: gear,
    top: top,
    accent: accent ?? this.accent,
    skin: skin ?? this.skin,
    hair: hair ?? this.hair,
    beard: beard ?? this.beard,
  );
}

/// One athlete in a circle.
class AthletePortrait extends StatelessWidget {
  const AthletePortrait({super.key, required this.look, this.size = 64});

  final AthleteLook look;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: ClipOval(
        child: CustomPaint(painter: AthletePainter(look), isComplex: true, willChange: false),
      ),
    );
  }
}

class AthletePainter extends CustomPainter {
  const AthletePainter(this.look);

  final AthleteLook look;

  @override
  bool shouldRepaint(AthletePainter old) => old.look != look;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.shortestSide;
    canvas.save();
    canvas.translate((size.width - w) / 2, (size.height - w) / 2);
    canvas.scale(w);
    // Frame the head: it is what a small circle needs to show.
    canvas
      ..translate(0.5, 0.44)
      ..scale(1.16)
      ..translate(-0.5, -0.44);
    _Draw(canvas, look).all();
    canvas.restore();
  }
}

Color _mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;
Color _dark(Color c, double t) => _mix(c, const Color(0xFF000000), t);
Color _light(Color c, double t) => _mix(c, const Color(0xFFFFFFFF), t);
MaskFilter _blur(double r) => MaskFilter.blur(BlurStyle.normal, r);

/// The drawing, in a unit square. The figure faces you, lit from the upper
/// left, with the accent as a rim light on the right.
class _Draw {
  _Draw(this.c, this.l)
    : male = l.sex == Sex.male,
      hw = l.sex == Sex.male ? 0.152 : 0.142,
      nw = l.sex == Sex.male ? 0.074 : 0.056,
      sw = l.sex == Sex.male ? 0.43 : 0.35;

  final Canvas c;
  final AthleteLook l;
  final bool male;

  /// Half widths of the head, the neck and the shoulders.
  final double hw;
  final double nw;
  final double sw;

  static const cx = 0.5;

  Color get skin => l.skin;
  Color get shade => _dark(l.skin, 0.42);
  Color get cloth => const Color(0xFF17181C);
  bool get hooded => l.gear == Gear.hood;

  Paint fill(Color color, [double blur = 0]) {
    final p = Paint()
      ..color = color
      ..isAntiAlias = true;
    if (blur > 0) p.maskFilter = _blur(blur);
    return p;
  }

  Paint stroke(Color color, double width, [double blur = 0]) {
    final p = fill(color, blur)
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    return p;
  }

  void all() {
    backdrop();
    final head = headPath();
    final body = torsoPath();
    final neck = neckPath();

    if (hooded) hoodBack();
    hairBack();

    // Body.
    c.drawPath(body, fill(skin));
    torsoShading(body);
    outfit(body);
    if (l.gear == Gear.towel) towel();

    // Neck and head.
    c.drawPath(neck, fill(skin));
    c.save();
    c.clipPath(neck);
    c.drawRect(
      Rect.fromLTRB(cx, 0.5, cx + nw + 0.02, 0.75),
      fill(shade.withValues(alpha: 0.55), 0.02),
    );
    c.drawOval(
      Rect.fromCenter(center: const Offset(cx, 0.585), width: hw * 2, height: 0.08),
      fill(_dark(skin, 0.6).withValues(alpha: 0.8), 0.018),
    );
    c.restore();
    if (l.top == Top.hoodie) hoodieCollar();

    if (l.cut == Cut.bun || l.cut == Cut.topKnot) bunOnTop();
    ears();
    c.drawPath(head, fill(skin));
    faceShading(head);
    face();
    beard(head);
    hairFront(head);
    gear(head);
    if (hooded) hoodFront(head);

    var outline = Path.combine(PathOperation.union, head, body);
    outline = Path.combine(PathOperation.union, outline, neck);
    for (final s in [-1.0, 1.0]) {
      outline = Path.combine(
        PathOperation.union,
        outline,
        Path()..addOval(
          Rect.fromCenter(center: Offset(cx + s * (hw + 0.006), 0.43), width: 0.05, height: 0.085),
        ),
      );
    }
    if (hooded) outline = Path.combine(PathOperation.union, outline, hoodOuter());
    rimLight(outline);
  }

  // ---------------------------------------------------------------- backdrop

  void backdrop() {
    c.drawRect(const Rect.fromLTWH(0, 0, 1, 1), fill(const Color(0xFF0C0D10)));
    // A plate behind the head: a soft glow and one clean ring.
    c.drawCircle(const Offset(cx, 0.43), 0.36, fill(l.accent.withValues(alpha: 0.16), 0.06));
    c.drawCircle(const Offset(cx, 0.43), 0.33, stroke(l.accent.withValues(alpha: 0.55), 0.012));
    c.drawCircle(const Offset(cx, 0.43), 0.29, stroke(l.accent.withValues(alpha: 0.14), 0.004));
  }

  void rimLight(Path silhouette) {
    // Only the right-hand edges catch the accent light, and only below the
    // crown, so it reads as light from the side rather than an outline.
    final right = Path.combine(
      PathOperation.difference,
      silhouette,
      silhouette.shift(const Offset(-0.011, 0.002)),
    );
    c.save();
    c.clipRect(Rect.fromLTRB(cx + 0.06, 0.27, 1, 1));
    c.drawPath(right, fill(l.accent.withValues(alpha: 0.85), 0.0025));
    c.restore();
    final left = Path.combine(
      PathOperation.difference,
      silhouette,
      silhouette.shift(const Offset(0.007, 0.003)),
    );
    c.save();
    c.clipRect(Rect.fromLTRB(0, 0.27, cx - 0.06, 1));
    c.drawPath(left, fill(Colors.white.withValues(alpha: 0.2), 0.002));
    c.restore();
  }

  // ---------------------------------------------------------------- shapes

  Path mirrored(void Function(Path p, double s) half) {
    // Builds the right half, then the left half in reverse.
    final p = Path();
    half(p, 1);
    half(p, -1);
    p.close();
    return p;
  }

  Path headPath() {
    const top = 0.205;
    final jw = male ? hw * 0.88 : hw * 0.76;
    final cw = male ? 0.058 : 0.038;
    const chinY = 0.592;
    final p = Path()..moveTo(cx, top);
    p.cubicTo(cx + hw * 0.62, top, cx + hw, top + 0.06, cx + hw, 0.335);
    p.quadraticBezierTo(cx + hw * 1.02, 0.4, cx + hw * 0.97, 0.45);
    p.cubicTo(cx + hw * 0.95, 0.49, cx + jw + 0.01, 0.51, cx + jw, 0.53);
    p.cubicTo(cx + jw - 0.012, 0.56, cx + cw + 0.03, chinY - 0.005, cx + cw, chinY);
    p.quadraticBezierTo(cx, chinY + 0.01, cx - cw, chinY);
    p.cubicTo(cx - cw - 0.03, chinY - 0.005, cx - jw + 0.012, 0.56, cx - jw, 0.53);
    p.cubicTo(cx - jw - 0.01, 0.51, cx - hw * 0.95, 0.49, cx - hw * 0.97, 0.45);
    p.quadraticBezierTo(cx - hw * 1.02, 0.4, cx - hw, 0.335);
    p.cubicTo(cx - hw, top + 0.06, cx - hw * 0.62, top, cx, top);
    return p..close();
  }

  Path neckPath() {
    final p = Path()
      ..moveTo(cx - nw, 0.48)
      ..lineTo(cx + nw, 0.48)
      ..lineTo(cx + nw + 0.012, 0.66)
      ..quadraticBezierTo(cx, 0.7, cx - nw - 0.012, 0.66)
      ..close();
    return p;
  }

  Path torsoPath() {
    final trapY = male ? 0.66 : 0.69;
    final p = Path()..moveTo(cx - nw, 0.6);
    p.cubicTo(cx - nw - 0.05, trapY + 0.04, cx - sw + 0.12, trapY + 0.07, cx - sw + 0.02, 0.8);
    p.cubicTo(cx - sw - 0.06, 0.83, cx - sw - 0.07, 0.95, cx - sw - 0.05, 1.05);
    p.lineTo(cx + sw + 0.05, 1.05);
    p.cubicTo(cx + sw + 0.07, 0.95, cx + sw + 0.06, 0.83, cx + sw - 0.02, 0.8);
    p.cubicTo(cx + sw - 0.12, trapY + 0.07, cx + nw + 0.05, trapY + 0.04, cx + nw, 0.6);
    return p..close();
  }

  // ---------------------------------------------------------------- body

  void torsoShading(Path body) {
    c.save();
    c.clipPath(body);
    // Shadow side.
    c.drawOval(
      Rect.fromLTRB(cx + 0.06, 0.7, cx + sw + 0.2, 1.2),
      fill(shade.withValues(alpha: 0.55), 0.04),
    );
    // Delts: a soft highlight on top of each shoulder.
    for (final s in [-1.0, 1.0]) {
      c.drawOval(
        Rect.fromCenter(center: Offset(cx + s * (sw - 0.02), 0.86), width: 0.12, height: 0.12),
        fill(Colors.white.withValues(alpha: s < 0 ? 0.13 : 0.05), 0.02),
      );
      // The line where the delt meets the chest.
      final d = Path()
        ..moveTo(cx + s * (sw - 0.1), 0.79)
        ..quadraticBezierTo(cx + s * (sw - 0.11), 0.9, cx + s * (sw - 0.06), 1.02);
      c.drawPath(d, stroke(shade.withValues(alpha: 0.5), 0.008, 0.004));
    }
    // Traps catch the light.
    c.drawOval(
      Rect.fromCenter(center: Offset(cx - nw - 0.06, 0.7), width: 0.12, height: 0.05),
      fill(Colors.white.withValues(alpha: 0.12), 0.015),
    );
    // Collarbones.
    for (final s in [-1.0, 1.0]) {
      final p = Path()
        ..moveTo(cx + s * 0.02, 0.735)
        ..quadraticBezierTo(cx + s * 0.1, 0.72, cx + s * 0.2, 0.745);
      c.drawPath(p, stroke(shade.withValues(alpha: 0.45), 0.006, 0.003));
      c.drawPath(
        p.shift(const Offset(0, -0.008)),
        stroke(Colors.white.withValues(alpha: 0.1), 0.004),
      );
    }
    c.restore();
  }

  void outfit(Path body) {
    final cut = Path();
    switch (l.top) {
      case Top.tank || Top.crop:
        final strap = l.top == Top.crop ? 0.035 : 0.05;
        final scoop = l.top == Top.crop ? 0.8 : 0.86;
        final arm = l.top == Top.crop ? sw - 0.1 : sw - 0.08;
        cut
          ..moveTo(cx - nw - 0.02 - strap, 0.62)
          ..lineTo(cx - nw - 0.02, 0.62)
          ..quadraticBezierTo(cx - 0.02, scoop + 0.01, cx, scoop)
          ..quadraticBezierTo(cx + 0.02, scoop + 0.01, cx + nw + 0.02, 0.62)
          ..lineTo(cx + nw + 0.02 + strap, 0.62)
          ..cubicTo(cx + nw + 0.06 + strap, 0.85, cx + arm - 0.02, 0.9, cx + arm, 1.1)
          ..lineTo(cx - arm, 1.1)
          ..cubicTo(
            cx - arm + 0.02,
            0.9,
            cx - nw - 0.06 - strap,
            0.85,
            cx - nw - 0.02 - strap,
            0.62,
          )
          ..close();
      case Top.tee || Top.hoodie:
        final neckY = l.top == Top.hoodie ? 0.69 : 0.725;
        cut
          ..moveTo(-0.1, 0.6)
          ..lineTo(cx - nw - 0.03, 0.6)
          ..quadraticBezierTo(cx, neckY + 0.04, cx + nw + 0.03, 0.6)
          ..lineTo(1.1, 0.6)
          ..lineTo(1.1, 1.1)
          ..lineTo(-0.1, 1.1)
          ..close();
    }
    final shirt = Path.combine(PathOperation.intersect, body, cut);
    c.drawPath(shirt, fill(cloth));
    c.save();
    c.clipPath(shirt);
    // Folds and shade on the cloth.
    c.drawOval(
      Rect.fromLTRB(cx + 0.04, 0.72, cx + sw + 0.2, 1.2),
      fill(Colors.black.withValues(alpha: 0.45), 0.04),
    );
    c.drawOval(
      Rect.fromCenter(center: Offset(cx - 0.12, 0.84), width: 0.18, height: 0.14),
      fill(Colors.white.withValues(alpha: 0.06), 0.03),
    );
    if (l.top == Top.tank || l.top == Top.crop) {
      // Pecs under the fabric.
      for (final s in [-1.0, 1.0]) {
        final p = Path()
          ..moveTo(cx + s * 0.015, 0.95)
          ..quadraticBezierTo(cx + s * 0.13, 0.99, cx + s * 0.2, 0.92);
        c.drawPath(p, stroke(Colors.black.withValues(alpha: 0.5), 0.01, 0.006));
      }
    }
    c.restore();
    // Accent trim along the neckline.
    final trim = Path.combine(PathOperation.intersect, cut, body);
    c.save();
    c.clipPath(Path()..addRect(const Rect.fromLTRB(0, 0.55, 1, 0.9)));
    c.drawPath(trim, stroke(l.accent.withValues(alpha: 0.85), 0.008));
    c.restore();
  }

  void towel() {
    final towel = _light(cloth, 0.78);
    for (final s in [-1.0, 1.0]) {
      final p = Path()
        ..moveTo(cx + s * (nw - 0.005), 0.6)
        ..cubicTo(cx + s * (nw + 0.07), 0.62, cx + s * (nw + 0.09), 0.68, cx + s * (nw + 0.1), 0.72)
        ..lineTo(cx + s * 0.14, 1.06)
        ..lineTo(cx + s * 0.04, 1.06)
        ..cubicTo(cx + s * 0.05, 0.86, cx + s * nw, 0.72, cx + s * (nw - 0.01), 0.66)
        ..close();
      c.drawPath(p, fill(s < 0 ? towel : _dark(towel, 0.25)));
      c.drawPath(
        Path()
          ..moveTo(cx + s * 0.09, 0.78)
          ..lineTo(cx + s * 0.1, 1.04),
        stroke(Colors.black.withValues(alpha: 0.16), 0.008, 0.004),
      );
    }
    // Back of the towel around the neck.
    c.drawPath(
      Path()
        ..moveTo(cx - nw - 0.01, 0.6)
        ..quadraticBezierTo(cx, 0.56, cx + nw + 0.01, 0.6),
      stroke(_dark(towel, 0.35), 0.03),
    );
  }

  void hoodieCollar() {
    // Drawstrings.
    for (final s in [-1.0, 1.0]) {
      c.drawLine(
        Offset(cx + s * 0.035, 0.7),
        Offset(cx + s * 0.045, 0.86),
        stroke(_light(cloth, 0.6), 0.008),
      );
      c.drawCircle(Offset(cx + s * 0.045, 0.87), 0.007, fill(l.accent));
    }
  }

  // ---------------------------------------------------------------- head

  void ears() {
    for (final s in [-1.0, 1.0]) {
      final r = Rect.fromCenter(
        center: Offset(cx + s * (hw + 0.006), 0.43),
        width: 0.05,
        height: 0.085,
      );
      c.drawOval(r, fill(s < 0 ? skin : _dark(skin, 0.25)));
      c.drawOval(r.deflate(0.012), fill(shade.withValues(alpha: 0.6), 0.004));
    }
  }

  void faceShading(Path head) {
    c.save();
    c.clipPath(head);
    // Shadow side, cheek hollows, under the brow and under the jaw.
    c.drawOval(
      Rect.fromLTRB(cx + hw * 0.25, 0.25, cx + hw * 1.6, 0.66),
      fill(shade.withValues(alpha: 0.6), 0.035),
    );
    for (final s in [-1.0, 1.0]) {
      c.drawOval(
        Rect.fromCenter(center: Offset(cx + s * hw * 0.72, 0.5), width: 0.05, height: 0.09),
        fill(shade.withValues(alpha: s < 0 ? 0.35 : 0.5), 0.016),
      );
    }
    c.drawRect(
      Rect.fromLTRB(cx - hw, 0.41, cx + hw, 0.44),
      fill(shade.withValues(alpha: 0.35), 0.012),
    );
    // Light on the forehead, the cheekbone and down the nose.
    c.drawOval(
      Rect.fromCenter(center: Offset(cx - 0.04, 0.3), width: 0.12, height: 0.07),
      fill(Colors.white.withValues(alpha: 0.16), 0.02),
    );
    c.drawOval(
      Rect.fromCenter(center: Offset(cx - hw * 0.55, 0.455), width: 0.06, height: 0.03),
      fill(Colors.white.withValues(alpha: 0.13), 0.012),
    );
    c.restore();
  }

  void face() {
    final ink = _dark(skin, 0.78);
    final brow = _dark(l.hair, male ? 0.1 : 0.2);
    // Brows: straight and low over the eyes, inner ends pulled down.
    for (final s in [-1.0, 1.0]) {
      final t = male ? 0.016 : 0.01;
      final p = Path()
        ..moveTo(cx + s * 0.022, 0.402)
        ..lineTo(cx + s * 0.098, 0.39)
        ..lineTo(cx + s * 0.1, 0.39 + t * 0.7)
        ..lineTo(cx + s * 0.024, 0.402 + t)
        ..close();
      c.drawPath(p, fill(brow));
    }
    if (l.gear != Gear.shades) {
      for (final s in [-1.0, 1.0]) {
        final ex = cx + s * 0.062;
        const ey = 0.428;
        final open = male ? 0.011 : 0.014;
        final eye = Path()
          ..moveTo(ex - 0.028, ey)
          ..quadraticBezierTo(ex, ey - open * 1.6, ex + 0.028, ey - 0.002)
          ..quadraticBezierTo(ex, ey + open, ex - 0.028, ey)
          ..close();
        c.drawPath(eye, fill(_light(skin, 0.55)));
        c.save();
        c.clipPath(eye);
        c.drawCircle(Offset(ex + s * 0.002, ey - 0.002), 0.012, fill(const Color(0xFF2A1B12)));
        c.drawCircle(Offset(ex + s * 0.002, ey - 0.002), 0.006, fill(const Color(0xFF050302)));
        c.restore();
        c.drawCircle(
          Offset(ex - 0.004, ey - 0.005),
          0.0028,
          fill(Colors.white.withValues(alpha: 0.9)),
        );
        // The upper lid: heavy, for a level, focused look.
        final lid = Path()
          ..moveTo(ex - 0.03, ey + 0.001)
          ..quadraticBezierTo(ex, ey - open * 1.75, ex + 0.03, ey - 0.002);
        c.drawPath(lid, stroke(ink, male ? 0.006 : 0.0075));
        if (!male) {
          c.drawLine(
            Offset(ex + s * 0.03, ey - 0.003),
            Offset(ex + s * 0.038, ey - 0.008),
            stroke(ink, 0.004),
          );
        }
      }
    }
    // Nose.
    final nose = Path()
      ..moveTo(cx + 0.008, 0.43)
      ..quadraticBezierTo(cx + 0.018, 0.47, cx + 0.022, 0.5);
    c.drawPath(nose, stroke(shade.withValues(alpha: 0.7), 0.008, 0.004));
    c.drawLine(
      const Offset(cx - 0.006, 0.44),
      const Offset(cx - 0.006, 0.49),
      stroke(Colors.white.withValues(alpha: 0.16), 0.006, 0.003),
    );
    for (final s in [-1.0, 1.0]) {
      c.drawOval(
        Rect.fromCenter(center: Offset(cx + s * 0.017, 0.506), width: 0.016, height: 0.008),
        fill(ink.withValues(alpha: 0.7)),
      );
    }
    c.drawOval(
      Rect.fromCenter(center: const Offset(cx, 0.497), width: 0.04, height: 0.02),
      fill(Colors.white.withValues(alpha: 0.08), 0.006),
    );
    mouth();
  }

  void mouth() {
    final lip = male ? _dark(skin, 0.3) : _mix(_dark(skin, 0.2), const Color(0xFFB0485A), 0.35);
    const y = 0.543;
    final half = male ? 0.04 : 0.036;
    if (!male) {
      final upper = Path()
        ..moveTo(cx - half, y)
        ..quadraticBezierTo(cx - 0.012, y - 0.014, cx, y - 0.008)
        ..quadraticBezierTo(cx + 0.012, y - 0.014, cx + half, y)
        ..close();
      final lower = Path()
        ..moveTo(cx - half, y)
        ..quadraticBezierTo(cx, y + 0.02, cx + half, y)
        ..close();
      c.drawPath(upper, fill(_dark(lip, 0.15)));
      c.drawPath(lower, fill(lip));
    } else {
      c.drawOval(
        Rect.fromCenter(center: const Offset(cx, y + 0.012), width: 0.05, height: 0.012),
        fill(Colors.white.withValues(alpha: 0.1), 0.004),
      );
    }
    // A flat, closed line.
    final line = Path()
      ..moveTo(cx - half, y + 0.001)
      ..quadraticBezierTo(cx, y - 0.002, cx + half, y + 0.002);
    c.drawPath(line, stroke(_dark(skin, 0.7), 0.0055));
  }

  void beard(Path head) {
    if (l.beard == Beard.none) return;
    final full = l.beard == Beard.full;
    final p = Path()
      ..moveTo(cx - hw * 0.99, 0.4)
      ..lineTo(cx - hw * 0.9, 0.4)
      ..quadraticBezierTo(cx - hw * 0.85, 0.48, cx - 0.06, 0.505)
      ..quadraticBezierTo(cx, 0.495, cx + 0.06, 0.505)
      ..quadraticBezierTo(cx + hw * 0.85, 0.48, cx + hw * 0.9, 0.4)
      ..lineTo(cx + hw * 0.99, 0.4)
      ..lineTo(cx + hw * 1.2, 0.7)
      ..lineTo(cx - hw * 1.2, 0.7)
      ..close();
    final grown = full
        ? Path.combine(
            PathOperation.union,
            head,
            Path()..addOval(
              Rect.fromCenter(center: const Offset(cx, 0.585), width: 0.15, height: 0.07),
            ),
          )
        : head;
    final area = Path.combine(PathOperation.intersect, grown, p);
    final hair = l.hair;
    c.drawPath(area, fill(hair.withValues(alpha: full ? 0.97 : 0.4), full ? 0.002 : 0.004));
    if (full) {
      c.save();
      c.clipPath(area);
      c.drawOval(
        Rect.fromLTRB(cx + 0.02, 0.45, cx + hw * 1.4, 0.7),
        fill(Colors.black.withValues(alpha: 0.35), 0.03),
      );
      c.drawOval(
        Rect.fromCenter(center: Offset(cx - 0.05, 0.56), width: 0.06, height: 0.04),
        fill(Colors.white.withValues(alpha: 0.08), 0.01),
      );
      c.restore();
      // Mouth over the beard, with the lip showing.
      c.drawOval(
        Rect.fromCenter(center: const Offset(cx, 0.546), width: 0.07, height: 0.016),
        fill(_dark(skin, 0.35)),
      );
      mouth();
    }
  }

  /// The hairline region of the skull, for caps of hair, hats and bands.
  Path scalp(Path head, double line) {
    final cap = Path()
      ..moveTo(-0.1, -0.1)
      ..lineTo(1.1, -0.1)
      ..lineTo(1.1, line + 0.05)
      ..lineTo(cx + hw * 0.92, line + 0.05)
      ..quadraticBezierTo(cx + hw * 0.6, line - 0.035, cx, line - 0.028)
      ..quadraticBezierTo(cx - hw * 0.6, line - 0.035, cx - hw * 0.92, line + 0.05)
      ..lineTo(-0.1, line + 0.05)
      ..close();
    final grown = Path()
      ..addOval(Rect.fromCenter(center: const Offset(cx, 0.33), width: hw * 2.1, height: 0.27));
    return Path.combine(
      PathOperation.intersect,
      Path.combine(PathOperation.union, head, grown),
      cap,
    );
  }

  void hairBack() {
    final hair = _dark(l.hair, 0.15);
    switch (l.cut) {
      case Cut.long:
        if (hooded) {
          for (final s in [-1.0, 1.0]) {
            c.drawPath(
              Path()
                ..moveTo(cx + s * hw * 0.7, 0.4)
                ..quadraticBezierTo(cx + s * (hw + 0.05), 0.6, cx + s * (hw + 0.03), 0.8)
                ..lineTo(cx + s * (hw - 0.03), 0.8)
                ..quadraticBezierTo(cx + s * hw, 0.6, cx + s * hw * 0.6, 0.45)
                ..close(),
              fill(hair),
            );
          }
          return;
        }
        final p = Path()
          ..moveTo(cx, 0.19)
          ..cubicTo(cx + hw * 1.3, 0.18, cx + hw * 1.25, 0.5, cx + hw + 0.06, 0.82)
          ..lineTo(cx - hw - 0.06, 0.82)
          ..cubicTo(cx - hw * 1.25, 0.5, cx - hw * 1.3, 0.18, cx, 0.19)
          ..close();
        c.drawPath(p, fill(hair));
        c.drawPath(p, stroke(Colors.black.withValues(alpha: 0.35), 0.03, 0.02));
      case Cut.ponytail:
        final p = Path()
          ..moveTo(cx + hw * 0.6, 0.24)
          ..cubicTo(cx + hw + 0.12, 0.22, cx + hw + 0.1, 0.5, cx + hw + 0.04, 0.68)
          ..quadraticBezierTo(cx + hw, 0.6, cx + hw * 0.92, 0.42)
          ..close();
        c.drawPath(p, fill(hair));
        c.drawPath(
          Path()
            ..moveTo(cx + hw + 0.04, 0.3)
            ..quadraticBezierTo(cx + hw + 0.07, 0.45, cx + hw + 0.035, 0.6),
          stroke(Colors.white.withValues(alpha: 0.12), 0.006, 0.003),
        );
      default:
        break;
    }
  }

  void bunOnTop() {
    final hair = _dark(l.hair, 0.1);
    final r = l.cut == Cut.bun ? 0.058 : 0.045;
    final o = Offset(cx + (l.cut == Cut.bun ? 0.0 : 0.01), 0.19);
    c.drawCircle(o, r, fill(hair));
    c.drawCircle(
      o.translate(-r * 0.3, -r * 0.3),
      r * 0.45,
      fill(Colors.white.withValues(alpha: 0.1), 0.01),
    );
    c.drawLine(
      Offset(o.dx - r * 0.8, o.dy + r * 0.75),
      Offset(o.dx + r * 0.8, o.dy + r * 0.75),
      stroke(l.accent, 0.012),
    );
  }

  void hairFront(Path head) {
    final hair = l.hair;
    switch (l.cut) {
      case Cut.bald:
        c.save();
        c.clipPath(head);
        c.drawOval(
          Rect.fromCenter(center: Offset(cx - 0.05, 0.24), width: 0.1, height: 0.045),
          fill(Colors.white.withValues(alpha: 0.22), 0.012),
        );
        c.restore();
      case Cut.buzz:
        c.drawPath(scalp(head, 0.29), fill(hair.withValues(alpha: 0.78)));
      case Cut.fade:
        c.drawPath(scalp(head, 0.29), fill(hair.withValues(alpha: 0.5)));
        final top = Path()
          ..moveTo(cx - hw * 0.86, 0.29)
          ..cubicTo(cx - hw * 0.95, 0.17, cx - 0.04, 0.12, cx + 0.03, 0.135)
          ..cubicTo(cx + hw * 0.8, 0.15, cx + hw * 1.0, 0.22, cx + hw * 0.88, 0.3)
          ..quadraticBezierTo(cx + hw * 0.4, 0.255, cx - 0.02, 0.275)
          ..quadraticBezierTo(cx - hw * 0.5, 0.29, cx - hw * 0.86, 0.29)
          ..close();
        c.drawPath(top, fill(hair));
        c.drawPath(
          Path()
            ..moveTo(cx - hw * 0.5, 0.2)
            ..quadraticBezierTo(cx, 0.15, cx + hw * 0.5, 0.18),
          stroke(Colors.white.withValues(alpha: 0.18), 0.01, 0.006),
        );
      case Cut.bun || Cut.topKnot || Cut.ponytail:
        final cap = scalp(head, l.cut == Cut.topKnot ? 0.285 : 0.3);
        c.drawPath(cap, fill(hair));
        c.save();
        c.clipPath(cap);
        // Combed back: a sheen and a few lines.
        c.drawOval(
          Rect.fromCenter(center: Offset(cx - 0.04, 0.24), width: 0.16, height: 0.06),
          fill(Colors.white.withValues(alpha: 0.14), 0.015),
        );
        for (final dx in [-0.06, -0.02, 0.03, 0.07]) {
          c.drawLine(
            Offset(cx + dx * 1.3, 0.31),
            Offset(cx + dx * 0.4, 0.2),
            stroke(Colors.black.withValues(alpha: 0.18), 0.004),
          );
        }
        c.restore();
      case Cut.long:
        if (hooded) {
          c.drawPath(scalp(head, 0.32), fill(hair));
          return;
        }
        final cap = scalp(head, 0.3);
        c.drawPath(cap, fill(hair));
        // A side part with hair falling past the face.
        for (final s in [-1.0, 1.0]) {
          c.drawPath(
            Path()
              ..moveTo(cx - 0.02, 0.21)
              ..cubicTo(
                cx + s * hw * 0.9,
                0.24,
                cx + s * (hw + 0.01),
                0.36,
                cx + s * (hw + 0.02),
                0.6,
              )
              ..lineTo(cx + s * (hw - 0.01), 0.6)
              ..cubicTo(cx + s * hw * 0.95, 0.4, cx + s * hw * 0.7, 0.3, cx - 0.02, 0.24)
              ..close(),
            fill(hair),
          );
        }
        c.drawPath(
          Path()
            ..moveTo(cx - hw * 0.6, 0.23)
            ..quadraticBezierTo(cx - 0.02, 0.2, cx + hw * 0.5, 0.24),
          stroke(Colors.white.withValues(alpha: 0.16), 0.008, 0.005),
        );
      case Cut.pixie:
        c.drawPath(scalp(head, 0.3), fill(hair));
        final fringe = Path()
          ..moveTo(cx - hw * 0.95, 0.3)
          ..cubicTo(cx - hw * 0.8, 0.19, cx + hw * 0.6, 0.15, cx + hw * 1.02, 0.3)
          ..quadraticBezierTo(cx + hw * 0.4, 0.27, cx - hw * 0.2, 0.355)
          ..quadraticBezierTo(cx - hw * 0.6, 0.31, cx - hw * 0.95, 0.3)
          ..close();
        c.drawPath(fringe, fill(hair));
        c.drawPath(
          Path()
            ..moveTo(cx - hw * 0.4, 0.25)
            ..quadraticBezierTo(cx + 0.02, 0.21, cx + hw * 0.6, 0.27),
          stroke(Colors.white.withValues(alpha: 0.16), 0.008, 0.005),
        );
    }
  }

  // ---------------------------------------------------------------- gear

  void gear(Path head) {
    switch (l.gear) {
      case Gear.cap:
        // Backwards cap: the crown, then the band and the snap across the brow.
        // Snug on the skull, a touch bigger than the hair underneath.
        final shape = scalp(head, 0.3).transform(
          (Matrix4.identity()
                ..translateByDouble(cx, 0.3, 0, 1)
                ..scaleByDouble(1.07, 1.06, 1, 1)
                ..translateByDouble(-cx, -0.3, 0, 1))
              .storage,
        );
        c.drawPath(shape, fill(cloth));
        c.save();
        c.clipPath(shape);
        c.drawOval(
          Rect.fromCenter(center: Offset(cx - 0.05, 0.2), width: 0.16, height: 0.08),
          fill(Colors.white.withValues(alpha: 0.12), 0.02),
        );
        c.drawOval(
          Rect.fromLTRB(cx + 0.03, 0.15, cx + hw + 0.08, 0.36),
          fill(Colors.black.withValues(alpha: 0.4), 0.03),
        );
        c.drawLine(
          const Offset(cx, 0.15),
          const Offset(cx, 0.31),
          stroke(Colors.black.withValues(alpha: 0.35), 0.004),
        );
        c.restore();
        // The snapback opening with hair showing through, and the strap.
        final gap = Rect.fromCenter(center: const Offset(cx, 0.3), width: 0.07, height: 0.05);
        c.drawRRect(
          RRect.fromRectAndRadius(gap, const Radius.circular(0.02)),
          fill(_dark(l.hair, 0.1)),
        );
        c.drawLine(
          Offset(gap.left - 0.01, 0.29),
          Offset(gap.right + 0.01, 0.29),
          stroke(l.accent, 0.01),
        );
      case Gear.headband:
        final band = Path.combine(
          PathOperation.intersect,
          Path.combine(PathOperation.union, head, scalp(head, 0.3)),
          Path()..addRect(const Rect.fromLTRB(0, 0.29, 1, 0.33)),
        );
        final grown = band.transform(
          (Matrix4.identity()
                ..translateByDouble(cx, 0.31, 0, 1)
                ..scaleByDouble(1.04, 1, 1, 1)
                ..translateByDouble(-cx, -0.31, 0, 1))
              .storage,
        );
        c.drawPath(grown, fill(l.accent));
        c.drawPath(
          grown,
          fill(Colors.black.withValues(alpha: 0.35), 0.01)..blendMode = BlendMode.srcATop,
        );
        c.save();
        c.clipPath(grown);
        c.drawRect(
          Rect.fromLTRB(cx + 0.02, 0.28, 1, 0.34),
          fill(Colors.black.withValues(alpha: 0.3), 0.02),
        );
        c.restore();
      case Gear.headphones:
        final band = Path()
          ..moveTo(cx - hw - 0.03, 0.42)
          ..cubicTo(cx - hw - 0.04, 0.12, cx + hw + 0.04, 0.12, cx + hw + 0.03, 0.42);
        c.drawPath(band, stroke(cloth, 0.03));
        c.drawPath(band, stroke(Colors.white.withValues(alpha: 0.12), 0.008));
        for (final s in [-1.0, 1.0]) {
          final cup = RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(cx + s * (hw + 0.022), 0.44),
              width: 0.065,
              height: 0.12,
            ),
            const Radius.circular(0.03),
          );
          c.drawRRect(cup, fill(cloth));
          c.drawRRect(cup.deflate(0.012), stroke(l.accent, 0.008));
          c.drawRRect(cup, stroke(Colors.white.withValues(alpha: 0.12), 0.003));
        }
      case Gear.shades:
        final lenses = Path();
        for (final s in [-1.0, 1.0]) {
          final x0 = cx + s * 0.012;
          final x1 = cx + s * 0.11;
          lenses
            ..moveTo(x0, 0.408)
            ..lineTo(x1, 0.404)
            ..lineTo(x1 - s * 0.008, 0.44)
            ..quadraticBezierTo(cx + s * 0.06, 0.455, x0 + s * 0.006, 0.44)
            ..close();
        }
        c.drawPath(lenses, fill(const Color(0xFF060607)));
        c.save();
        c.clipPath(lenses);
        for (final s in [-1.0, 1.0]) {
          c.drawLine(
            Offset(cx + s * 0.03, 0.448),
            Offset(cx + s * 0.07, 0.4),
            stroke(l.accent.withValues(alpha: 0.75), 0.008),
          );
        }
        c.restore();
        c.drawPath(lenses, stroke(Colors.white.withValues(alpha: 0.2), 0.003));
        c.drawLine(
          const Offset(cx - 0.12, 0.405),
          const Offset(cx + 0.12, 0.405),
          stroke(const Color(0xFF060607), 0.008),
        );
      case Gear.hood || Gear.towel || Gear.none:
        break;
    }
  }

  Path hoodOuter() => Path()
    ..moveTo(cx, 0.105)
    ..cubicTo(cx + hw + 0.12, 0.1, cx + hw + 0.12, 0.42, cx + hw + 0.1, 0.62)
    ..quadraticBezierTo(cx + hw + 0.12, 0.7, cx + sw - 0.04, 0.82)
    ..lineTo(cx - sw + 0.04, 0.82)
    ..quadraticBezierTo(cx - hw - 0.12, 0.7, cx - hw - 0.1, 0.62)
    ..cubicTo(cx - hw - 0.12, 0.42, cx - hw - 0.12, 0.1, cx, 0.105)
    ..close();

  Path hoodOpening() => Path()
    ..moveTo(cx, 0.175)
    ..cubicTo(cx + hw + 0.04, 0.17, cx + hw + 0.035, 0.42, cx + hw * 0.92, 0.6)
    ..quadraticBezierTo(cx, 0.69, cx - hw * 0.92, 0.6)
    ..cubicTo(cx - hw - 0.035, 0.42, cx - hw - 0.04, 0.17, cx, 0.175)
    ..close();

  void hoodBack() {
    c.drawPath(hoodOuter(), fill(_light(cloth, 0.04)));
    // The dark inside of the hood.
    c.drawPath(hoodOpening(), fill(const Color(0xFF050506)));
  }

  void hoodFront(Path head) {
    final ring = Path.combine(PathOperation.difference, hoodOuter(), hoodOpening());
    c.drawPath(ring, fill(_light(cloth, 0.06)));
    c.save();
    c.clipPath(ring);
    c.drawOval(
      Rect.fromLTRB(cx + 0.05, 0.05, cx + 0.5, 0.9),
      fill(Colors.black.withValues(alpha: 0.5), 0.05),
    );
    c.drawOval(
      Rect.fromCenter(center: Offset(cx - hw - 0.05, 0.3), width: 0.06, height: 0.22),
      fill(Colors.white.withValues(alpha: 0.12), 0.03),
    );
    c.restore();
    // The hood throws the top of the face into shadow; the eyes still catch
    // the light.
    c.save();
    c.clipPath(head);
    c.drawRect(Rect.fromLTRB(0, 0, 1, 0.43), fill(Colors.black.withValues(alpha: 0.55), 0.035));
    c.restore();
    for (final s in [-1.0, 1.0]) {
      c.drawCircle(
        Offset(cx + s * 0.062 - 0.004, 0.423),
        0.0032,
        fill(Colors.white.withValues(alpha: 0.85)),
      );
      c.drawCircle(
        Offset(cx + s * 0.062, 0.426),
        0.012,
        fill(l.accent.withValues(alpha: 0.18), 0.008),
      );
    }
  }
}

/// For tests and previews: paints [look] into a square image.
Future<ui.Image> renderAthlete(AthleteLook look, int px) async {
  final rec = ui.PictureRecorder();
  AthletePainter(look).paint(Canvas(rec), Size.square(px.toDouble()));
  return rec.endRecording().toImage(px, px);
}

/// Mostly for the picker: a stable order for the styles of one sex first.
List<AthleteLook> athletesFor(Sex sex) => [
  ...AthleteLook.all.where((l) => l.sex == sex),
  ...AthleteLook.all.where((l) => l.sex != sex),
];

extension AthleteTint on AthleteLook {
  /// This style in the person's own skin, hair and beard.
  AthleteLook tintedFor(AvatarSpec spec) => copyWith(
    skin: spec.skin,
    hair: spec.hair,
    beard: sex == Sex.female
        ? Beard.none
        : switch (spec.facialHair) {
            0 => Beard.none,
            1 => Beard.stubble,
            _ => Beard.full,
          },
  );
}
