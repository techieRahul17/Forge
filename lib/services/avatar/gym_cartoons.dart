import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Cute gym-cartoon display pictures.
///
/// These are drawn, not shipped as images: twelve PNG sets across five
/// densities would be ~60 files and a megabyte, and they could not be recoloured
/// or animated. One parameterised painter gives crisp art at any size, in both
/// themes, for nothing.
///
/// The DP is deliberately *separate* from the body avatar — the physique figure
/// is earned and honest, this is just a face you like looking at.
enum CartoonEar { pointed, round, long, floppy, frill, tiny }

enum CartoonMark { none, pandaPatch, tigerStripe, foxMask, cowSpot }

enum CartoonProp { dumbbell, shaker, bottle, towel, plate, kettlebell }

class GymCartoon {
  const GymCartoon({
    required this.id,
    required this.name,
    required this.fur,
    required this.furDark,
    required this.muzzle,
    required this.ear,
    required this.prop,
    required this.bg,
    this.mark = CartoonMark.none,
    this.band,
  });

  final String id;
  final String name;
  final Color fur;
  final Color furDark;
  final Color muzzle;
  final CartoonEar ear;
  final CartoonMark mark;
  final CartoonProp prop;

  /// Sweatband colour, or null for no band.
  final Color? band;

  final List<Color> bg;

  static const all = <GymCartoon>[
    GymCartoon(
      id: 'ironCat',
      name: 'Iron Cat',
      fur: Color(0xFFF6A94A),
      furDark: Color(0xFFD07C22),
      muzzle: Color(0xFFFFE7C7),
      ear: CartoonEar.pointed,
      prop: CartoonProp.dumbbell,
      band: Color(0xFFFF4D79),
      bg: [Color(0xFFFFD9A0), Color(0xFFFF9E5E)],
    ),
    GymCartoon(
      id: 'benchBear',
      name: 'Bench Bear',
      fur: Color(0xFF9C6B4A),
      furDark: Color(0xFF6E4630),
      muzzle: Color(0xFFE2C3A4),
      ear: CartoonEar.round,
      prop: CartoonProp.dumbbell,
      bg: [Color(0xFFE9CDB4), Color(0xFFBE8C63)],
    ),
    GymCartoon(
      id: 'squatShiba',
      name: 'Squat Shiba',
      fur: Color(0xFFE8A85A),
      furDark: Color(0xFFC57A2E),
      muzzle: Color(0xFFFFF3E3),
      ear: CartoonEar.pointed,
      prop: CartoonProp.towel,
      bg: [Color(0xFFFFE6C2), Color(0xFFE9A85A)],
    ),
    GymCartoon(
      id: 'pumpPanda',
      name: 'Pump Panda',
      fur: Color(0xFFF7F7FA),
      furDark: Color(0xFF2B2F3A),
      muzzle: Color(0xFFFFFFFF),
      ear: CartoonEar.round,
      mark: CartoonMark.pandaPatch,
      prop: CartoonProp.shaker,
      bg: [Color(0xFFD9E4F5), Color(0xFF9FB3D0)],
    ),
    GymCartoon(
      id: 'cardioBunny',
      name: 'Cardio Bunny',
      fur: Color(0xFFFFD9E4),
      furDark: Color(0xFFE79BB6),
      muzzle: Color(0xFFFFF2F6),
      ear: CartoonEar.long,
      prop: CartoonProp.bottle,
      band: Color(0xFF9B5CFF),
      bg: [Color(0xFFFFE3EF), Color(0xFFFFA8C8)],
    ),
    GymCartoon(
      id: 'flexFrog',
      name: 'Flex Frog',
      fur: Color(0xFF8BD46A),
      furDark: Color(0xFF4E9B3A),
      muzzle: Color(0xFFD9F5C8),
      ear: CartoonEar.tiny,
      prop: CartoonProp.kettlebell,
      band: Color(0xFFFFC93C),
      bg: [Color(0xFFD8F3C4), Color(0xFF7FC65C)],
    ),
    GymCartoon(
      id: 'pressPenguin',
      name: 'Press Penguin',
      fur: Color(0xFF2E3A50),
      furDark: Color(0xFF1A2231),
      muzzle: Color(0xFFF4F7FC),
      ear: CartoonEar.tiny,
      prop: CartoonProp.plate,
      bg: [Color(0xFFBFD4EA), Color(0xFF6E8CB0)],
    ),
    GymCartoon(
      id: 'fitFox',
      name: 'Fit Fox',
      fur: Color(0xFFF08A45),
      furDark: Color(0xFFC2591E),
      muzzle: Color(0xFFFFF4E8),
      ear: CartoonEar.pointed,
      mark: CartoonMark.foxMask,
      prop: CartoonProp.shaker,
      bg: [Color(0xFFFFDCC0), Color(0xFFEE9455)],
    ),
    GymCartoon(
      id: 'coreKoala',
      name: 'Core Koala',
      fur: Color(0xFFB4BCC9),
      furDark: Color(0xFF7C8697),
      muzzle: Color(0xFFE8ECF2),
      ear: CartoonEar.frill,
      prop: CartoonProp.towel,
      bg: [Color(0xFFDDE3EC), Color(0xFF9BA6B8)],
    ),
    GymCartoon(
      id: 'toughTiger',
      name: 'Tough Tiger',
      fur: Color(0xFFFFB347),
      furDark: Color(0xFF2B2119),
      muzzle: Color(0xFFFFF0D6),
      ear: CartoonEar.round,
      mark: CartoonMark.tigerStripe,
      prop: CartoonProp.kettlebell,
      band: Color(0xFF32E0C4),
      bg: [Color(0xFFFFE0AE), Color(0xFFF29A2E)],
    ),
    GymCartoon(
      id: 'absAxolotl',
      name: 'Abs Axolotl',
      fur: Color(0xFFFFC2D4),
      furDark: Color(0xFFF48FB1),
      muzzle: Color(0xFFFFE9F0),
      ear: CartoonEar.frill,
      prop: CartoonProp.bottle,
      bg: [Color(0xFFFFDCE8), Color(0xFFF799BC)],
    ),
    GymCartoon(
      id: 'calmCapy',
      name: 'Calm Capybara',
      fur: Color(0xFFB08155),
      furDark: Color(0xFF7E5A38),
      muzzle: Color(0xFFDCC3A6),
      ear: CartoonEar.tiny,
      prop: CartoonProp.towel,
      bg: [Color(0xFFE7D5BE), Color(0xFFB8916A)],
    ),
  ];

  static GymCartoon? byId(String id) {
    for (final c in all) {
      if (c.id == id) return c;
    }
    return null;
  }
}

/// Renders one [GymCartoon] as a circular display picture.
class GymCartoonView extends StatelessWidget {
  const GymCartoonView({
    super.key,
    required this.cartoon,
    this.size = 96,
    this.showBackground = true,
  });

  final GymCartoon cartoon;
  final double size;
  final bool showBackground;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: GymCartoonPainter(cartoon: cartoon, showBackground: showBackground),
      ),
    );
  }
}

class GymCartoonPainter extends CustomPainter {
  const GymCartoonPainter({required this.cartoon, this.showBackground = true});

  final GymCartoon cartoon;
  final bool showBackground;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    Offset o(double x, double y) => Offset(x * s, y * s);
    double u(double v) => v * s;

    final c = cartoon;

    // ---- Backdrop ----
    if (showBackground) {
      canvas.drawCircle(
        o(0.5, 0.5),
        s * 0.5,
        Paint()
          ..shader = LinearGradient(
            colors: c.bg,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ).createShader(Rect.fromLTWH(0, 0, s, s)),
      );
      // A couple of soft sparkles, because "cute aesthetic" is mostly sparkles.
      for (final sp in const [(0.18, 0.24, 0.030), (0.83, 0.30, 0.020), (0.26, 0.80, 0.018)]) {
        _sparkle(canvas, o(sp.$1, sp.$2), u(sp.$3));
      }
    }

    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: o(0.5, 0.5), radius: s * 0.5)));

    final fur = Paint()..color = c.fur;
    final dark = Paint()..color = c.furDark;

    // ---- Ears (behind the head) ----
    _ears(canvas, o, u, c, fur, dark);

    // ---- Shoulders ----
    canvas.drawPath(
      Path()..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: o(0.5, 1.02), width: u(0.74), height: u(0.44)),
          Radius.circular(u(0.20)),
        ),
      ),
      fur,
    );
    // Tank top
    canvas.drawPath(
      Path()..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: o(0.5, 1.06), width: u(0.62), height: u(0.34)),
          Radius.circular(u(0.14)),
        ),
      ),
      Paint()..color = c.band ?? c.furDark,
    );

    // ---- Head ----
    canvas.drawCircle(o(0.5, 0.50), u(0.30), fur);
    // Soft top-left light.
    canvas.drawCircle(
      o(0.40, 0.40),
      u(0.22),
      Paint()..color = Colors.white.withValues(alpha: 0.13),
    );

    _markings(canvas, o, u, c);

    // ---- Muzzle ----
    canvas.drawOval(
      Rect.fromCenter(center: o(0.5, 0.585), width: u(0.30), height: u(0.20)),
      Paint()..color = c.muzzle,
    );

    // ---- Eyes ----
    for (final ex in [0.395, 0.605]) {
      canvas.drawOval(
        Rect.fromCenter(center: o(ex, 0.487), width: u(0.085), height: u(0.10)),
        Paint()..color = const Color(0xFF23262F),
      );
      canvas.drawCircle(
        o(ex - 0.018, 0.468),
        u(0.022),
        Paint()..color = Colors.white.withValues(alpha: 0.95),
      );
    }

    // ---- Blush ----
    for (final bx in [0.305, 0.695]) {
      canvas.drawOval(
        Rect.fromCenter(center: o(bx, 0.565), width: u(0.11), height: u(0.065)),
        Paint()..color = const Color(0xFFFF8FAE).withValues(alpha: 0.45),
      );
    }

    // ---- Nose + mouth ----
    canvas.drawOval(
      Rect.fromCenter(center: o(0.5, 0.555), width: u(0.055), height: u(0.040)),
      Paint()..color = c.furDark,
    );
    final mouth = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = u(0.016)
      ..strokeCap = StrokeCap.round
      ..color = c.furDark;
    for (final side in [-1.0, 1.0]) {
      canvas.drawArc(
        Rect.fromCenter(center: o(0.5 + side * 0.032, 0.605), width: u(0.064), height: u(0.05)),
        0,
        math.pi,
        false,
        mouth,
      );
    }

    // ---- Sweatband ----
    if (c.band != null) {
      canvas.drawPath(
        Path()..addRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: o(0.5, 0.345), width: u(0.60), height: u(0.075)),
            Radius.circular(u(0.03)),
          ),
        ),
        Paint()..color = c.band!,
      );
      canvas.drawPath(
        Path()..addRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: o(0.5, 0.345), width: u(0.60), height: u(0.018)),
            Radius.circular(u(0.01)),
          ),
        ),
        Paint()..color = Colors.white.withValues(alpha: 0.30),
      );
    }

    // ---- Prop ----
    _prop(canvas, o, u, c);

    canvas.restore();
  }

  void _ears(
    Canvas canvas,
    Offset Function(double, double) o,
    double Function(double) u,
    GymCartoon c,
    Paint fur,
    Paint dark,
  ) {
    switch (c.ear) {
      case CartoonEar.pointed:
        for (final side in [-1.0, 1.0]) {
          canvas.drawPath(
            Path()
              ..moveTo(o(0.5 + side * 0.10, 0.30).dx, o(0, 0.30).dy)
              ..lineTo(o(0.5 + side * 0.28, 0.16).dx, o(0, 0.16).dy)
              ..lineTo(o(0.5 + side * 0.30, 0.40).dx, o(0, 0.40).dy)
              ..close(),
            fur,
          );
          canvas.drawPath(
            Path()
              ..moveTo(o(0.5 + side * 0.15, 0.30).dx, o(0, 0.30).dy)
              ..lineTo(o(0.5 + side * 0.25, 0.21).dx, o(0, 0.21).dy)
              ..lineTo(o(0.5 + side * 0.26, 0.35).dx, o(0, 0.35).dy)
              ..close(),
            Paint()..color = c.muzzle,
          );
        }
      case CartoonEar.round:
        for (final side in [-1.0, 1.0]) {
          canvas.drawCircle(o(0.5 + side * 0.26, 0.26), u(0.11), fur);
          canvas.drawCircle(o(0.5 + side * 0.26, 0.26), u(0.055), Paint()..color = c.muzzle);
        }
      case CartoonEar.long:
        for (final side in [-1.0, 1.0]) {
          final r = Rect.fromCenter(
            center: o(0.5 + side * 0.15, 0.20),
            width: u(0.13),
            height: u(0.36),
          );
          canvas.save();
          canvas.translate(r.center.dx, r.center.dy);
          canvas.rotate(side * 0.22);
          canvas.translate(-r.center.dx, -r.center.dy);
          canvas.drawOval(r, fur);
          canvas.drawOval(r.deflate(u(0.035)), Paint()..color = c.muzzle);
          canvas.restore();
        }
      case CartoonEar.floppy:
        for (final side in [-1.0, 1.0]) {
          canvas.drawOval(
            Rect.fromCenter(center: o(0.5 + side * 0.28, 0.42), width: u(0.16), height: u(0.26)),
            dark,
          );
        }
      case CartoonEar.frill:
        for (final side in [-1.0, 1.0]) {
          for (var i = 0; i < 3; i++) {
            canvas.drawCircle(
              o(0.5 + side * (0.28 + i * 0.035), 0.34 + i * 0.075),
              u(0.062 - i * 0.006),
              Paint()..color = c.furDark.withValues(alpha: 0.85),
            );
          }
        }
      case CartoonEar.tiny:
        for (final side in [-1.0, 1.0]) {
          canvas.drawCircle(o(0.5 + side * 0.26, 0.33), u(0.062), fur);
        }
    }
  }

  void _markings(
    Canvas canvas,
    Offset Function(double, double) o,
    double Function(double) u,
    GymCartoon c,
  ) {
    switch (c.mark) {
      case CartoonMark.pandaPatch:
        for (final side in [-1.0, 1.0]) {
          canvas.drawOval(
            Rect.fromCenter(center: o(0.5 + side * 0.105, 0.487), width: u(0.16), height: u(0.185)),
            Paint()..color = c.furDark,
          );
        }
      case CartoonMark.tigerStripe:
        final stripe = Paint()
          ..color = c.furDark
          ..strokeWidth = u(0.022)
          ..strokeCap = StrokeCap.round;
        for (final side in [-1.0, 1.0]) {
          for (var i = 0; i < 3; i++) {
            canvas.drawLine(
              o(0.5 + side * (0.16 + i * 0.055), 0.30 + i * 0.045),
              o(0.5 + side * (0.24 + i * 0.050), 0.345 + i * 0.045),
              stripe,
            );
          }
        }
      case CartoonMark.foxMask:
        canvas.drawPath(
          Path()
            ..moveTo(o(0.24, 0.50).dx, o(0, 0.50).dy)
            ..quadraticBezierTo(o(0.5, 0.40).dx, o(0, 0.40).dy, o(0.76, 0.50).dx, o(0, 0.50).dy)
            ..quadraticBezierTo(o(0.5, 0.44).dx, o(0, 0.44).dy, o(0.24, 0.50).dx, o(0, 0.50).dy)
            ..close(),
          Paint()..color = c.furDark.withValues(alpha: 0.5),
        );
      case CartoonMark.cowSpot:
      case CartoonMark.none:
        break;
    }
  }

  void _prop(
    Canvas canvas,
    Offset Function(double, double) o,
    double Function(double) u,
    GymCartoon c,
  ) {
    final metal = Paint()..color = const Color(0xFF3A4152);
    final centre = o(0.80, 0.845);

    switch (c.prop) {
      case CartoonProp.dumbbell:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: centre, width: u(0.20), height: u(0.035)),
            Radius.circular(u(0.02)),
          ),
          metal,
        );
        for (final side in [-1.0, 1.0]) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: centre.translate(side * u(0.095), 0),
                width: u(0.06),
                height: u(0.14),
              ),
              Radius.circular(u(0.02)),
            ),
            Paint()..color = const Color(0xFF232936),
          );
        }
      case CartoonProp.kettlebell:
        canvas.drawArc(
          Rect.fromCenter(center: centre.translate(0, -u(0.07)), width: u(0.13), height: u(0.13)),
          math.pi,
          math.pi,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = u(0.028)
            ..color = const Color(0xFF232936),
        );
        canvas.drawCircle(centre, u(0.085), metal);
      case CartoonProp.plate:
        canvas.drawCircle(centre, u(0.10), metal);
        canvas.drawCircle(centre, u(0.035), Paint()..color = c.bg.last);
      case CartoonProp.shaker:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: centre, width: u(0.13), height: u(0.20)),
            Radius.circular(u(0.035)),
          ),
          Paint()..color = const Color(0xFF3A4152),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: centre.translate(0, -u(0.115)),
              width: u(0.10),
              height: u(0.05),
            ),
            Radius.circular(u(0.02)),
          ),
          Paint()..color = c.band ?? const Color(0xFF232936),
        );
      case CartoonProp.bottle:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: centre, width: u(0.10), height: u(0.22)),
            Radius.circular(u(0.045)),
          ),
          Paint()..color = const Color(0xFF6FD3F5).withValues(alpha: 0.85),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: centre.translate(0, -u(0.125)),
              width: u(0.055),
              height: u(0.05),
            ),
            Radius.circular(u(0.018)),
          ),
          Paint()..color = const Color(0xFF2E3A50),
        );
      case CartoonProp.towel:
        canvas.save();
        canvas.translate(centre.dx, centre.dy);
        canvas.rotate(-0.22);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: u(0.19), height: u(0.15)),
            Radius.circular(u(0.03)),
          ),
          Paint()..color = Colors.white.withValues(alpha: 0.9),
        );
        canvas.drawLine(
          Offset(-u(0.08), 0),
          Offset(u(0.08), 0),
          Paint()
            ..color = c.band ?? c.furDark
            ..strokeWidth = u(0.022),
        );
        canvas.restore();
    }
  }

  void _sparkle(Canvas canvas, Offset at, double r) {
    final paint = Paint()..color = Colors.white.withValues(alpha: 0.55);
    final path = Path();
    for (var i = 0; i < 4; i++) {
      final a = i * math.pi / 2;
      path.moveTo(at.dx, at.dy);
      path.quadraticBezierTo(
        at.dx + math.cos(a + 0.4) * r * 0.5,
        at.dy + math.sin(a + 0.4) * r * 0.5,
        at.dx + math.cos(a) * r * 2,
        at.dy + math.sin(a) * r * 2,
      );
      path.quadraticBezierTo(
        at.dx + math.cos(a - 0.4) * r * 0.5,
        at.dy + math.sin(a - 0.4) * r * 0.5,
        at.dx,
        at.dy,
      );
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant GymCartoonPainter old) =>
      old.cartoon.id != cartoon.id || old.showBackground != showBackground;
}
