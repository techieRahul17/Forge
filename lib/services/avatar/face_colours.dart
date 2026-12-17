import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/painting.dart';

/// Skin and hair colours read from a square face photo.
class FaceColours {
  const FaceColours({this.skin, this.hair});

  final Color? skin;

  /// Null when the top of the photo does not look like hair (a shaved head, a
  /// hat, or a background showing through).
  final Color? hair;
}

/// Where the face sits in the crop. The crop screen draws its guide oval from
/// these numbers, so what the person lines up is what gets sampled.
abstract final class FaceGuide {
  static const center = Offset(0.5, 0.53);
  static const width = 0.54;
  static const height = 0.70;

  /// Patches of skin that are rarely covered: both cheeks and the forehead.
  static const skin = [
    (Offset(0.37, 0.61), 0.045),
    (Offset(0.63, 0.61), 0.045),
    (Offset(0.5, 0.33), 0.04),
  ];

  /// Patches just above and beside the forehead, where hair usually is.
  static const hair = [
    (Offset(0.5, 0.15), 0.05),
    (Offset(0.31, 0.22), 0.04),
    (Offset(0.69, 0.22), 0.04),
  ];
}

/// Reads [FaceColours] from [rgba], a square image [size] pixels wide in
/// straight RGBA order, framed with [FaceGuide].
///
/// Photos have shadows and highlights on the very patches we read, so each
/// colour is the average of the middle of the brightness range, not a single
/// pixel. Lighting is still in there, which is why the app shows the result
/// and lets the person change it.
FaceColours sampleFace(Uint8List rgba, int size) {
  List<(int, int, int)> patch(Offset at, double radius) {
    final cx = at.dx * size, cy = at.dy * size, r = radius * size;
    final out = <(int, int, int)>[];
    for (var y = (cy - r).floor(); y <= (cy + r).ceil(); y++) {
      for (var x = (cx - r).floor(); x <= (cx + r).ceil(); x++) {
        if (x < 0 || y < 0 || x >= size || y >= size) continue;
        if ((x - cx) * (x - cx) + (y - cy) * (y - cy) > r * r) continue;
        final i = (y * size + x) * 4;
        if (rgba[i + 3] < 200) continue;
        out.add((rgba[i], rgba[i + 1], rgba[i + 2]));
      }
    }
    return out;
  }

  double luma((int, int, int) p) => 0.299 * p.$1 + 0.587 * p.$2 + 0.114 * p.$3;

  Color? average(List<(int, int, int)> px, {required double from, required double to}) {
    if (px.length < 12) return null;
    px.sort((a, b) => luma(a).compareTo(luma(b)));
    final kept = px.sublist((px.length * from).floor(), (px.length * to).ceil());
    if (kept.isEmpty) return null;
    var r = 0, g = 0, b = 0;
    for (final p in kept) {
      r += p.$1;
      g += p.$2;
      b += p.$3;
    }
    return Color.fromARGB(255, r ~/ kept.length, g ~/ kept.length, b ~/ kept.length);
  }

  final skinPx = [for (final (at, r) in FaceGuide.skin) ...patch(at, r)];
  // Skin is warm: red at least as strong as blue. Lips, eyes and background
  // that strayed into a patch mostly are not.
  final warm = [
    for (final p in skinPx)
      if (p.$1 >= p.$3 && p.$1 >= p.$2 * 0.92) p,
  ];
  final skinRaw = average(warm.length >= skinPx.length * 0.3 ? warm : skinPx, from: 0.25, to: 0.85);
  final skin = skinRaw == null ? null : tameSkin(skinRaw);

  final hairPx = [for (final (at, r) in FaceGuide.hair) ...patch(at, r)];
  // Hair is the darker half of what is up there; the rest is shine or gaps.
  final hairRaw = average(hairPx, from: 0, to: 0.5);
  final hair = hairRaw == null || skinRaw == null || _distance(hairRaw, skinRaw) < 48
      ? null
      : hairRaw;

  return FaceColours(skin: skin, hair: hair);
}

/// Keeps a sampled skin colour inside what skin can be, so a blue-lit selfie
/// or a blown-out flash does not paint the avatar grey or white.
Color tameSkin(Color c) {
  final hsl = HSLColor.fromColor(c);
  final hue = hsl.hue > 300 ? hsl.hue - 360 : hsl.hue;
  return hsl
      .withHue(hue.clamp(8.0, 42.0) % 360)
      .withSaturation(hsl.saturation.clamp(0.18, 0.62))
      .withLightness(hsl.lightness.clamp(0.16, 0.86))
      .toColor();
}

double _distance(Color a, Color b) {
  final dr = (a.r - b.r) * 255, dg = (a.g - b.g) * 255, db = (a.b - b.b) * 255;
  return math.sqrt(dr * dr + dg * dg + db * db);
}
