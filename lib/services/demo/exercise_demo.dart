import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models/exercise_guide.dart';
import 'gear_demos.dart';
import 'home_demos.dart';

// =============================================================================
// Animated exercise demos.
//
// Every exercise gets a short looping demo drawn in code instead of a video
// file: it works offline, weighs nothing, follows the light/dark theme, and
// lights up the muscles being trained. A demo is a few key poses of a simple
// mannequin, interpolated and looped.
//
// ## Pose angles
//
// The figure faces +x (right). Every angle is absolute (not relative to the
// parent joint), which makes poses easy to write by eye:
//
//  * limbs (arm, forearm, thigh, shin, foot): measured from pointing straight
//    down; positive swings forward. 0 = hanging, π/2 = pointing forward,
//    π = straight up, -π/2 = pointing back.
//  * torso: measured from upright; positive leans forward. π/2 = lying face
//    down with head forward, -π/2 = lying on the back with head behind.
// =============================================================================

/// Body segment lengths, in "body units" (standing height ≈ 0.9).
abstract final class _L {
  static const torso = 0.28;
  static const neck = 0.045;
  static const head = 0.058;
  static const upperArm = 0.165;
  static const forearm = 0.145;
  static const thigh = 0.23;
  static const shin = 0.23;
  static const foot = 0.075;

  /// Half the shoulder / hip width, used by the front view.
  static const shoulderHalf = 0.085;
  static const hipHalf = 0.055;
}

/// One key pose. `…B` fields are the far-side limbs; null means "same as the
/// near side". In cyclic demos the far side is instead taken half a cycle
/// later, which is exactly how walking, running and pedalling alternate.
class DemoPose {
  const DemoPose({
    this.hipX = 0,
    this.hipY = 0,
    this.torso = 0,
    this.arm = 0,
    this.forearm = 0,
    this.thigh = 0,
    this.shin = 0,
    this.foot = math.pi / 2,
    this.armB,
    this.forearmB,
    this.thighB,
    this.shinB,
    this.footB,
    this.lift = 0,
  });

  final double hipX;

  /// Only used by [DemoAnchor.fixed]: hip height (negative = above ground).
  final double hipY;
  final double torso;
  final double arm;
  final double forearm;
  final double thigh;
  final double shin;
  final double foot;
  final double? armB;
  final double? forearmB;
  final double? thighB;
  final double? shinB;
  final double? footB;

  /// Extra height off the ground (jumps).
  final double lift;

  List<double> _vec() => [
    hipX,
    hipY,
    torso,
    arm,
    forearm,
    thigh,
    shin,
    foot,
    armB ?? arm,
    forearmB ?? forearm,
    thighB ?? thigh,
    shinB ?? shin,
    footB ?? foot,
    lift,
  ];

  static DemoPose _fromVec(List<double> v) => DemoPose(
    hipX: v[0],
    hipY: v[1],
    torso: v[2],
    arm: v[3],
    forearm: v[4],
    thigh: v[5],
    shin: v[6],
    foot: v[7],
    armB: v[8],
    forearmB: v[9],
    thighB: v[10],
    shinB: v[11],
    footB: v[12],
    lift: v[13],
  );
}

enum DemoView { side, front }

enum PlatformStyle { box, chair, table, wall }

/// Where a resistance band runs from: under the feet, hand to hand, or a fixed
/// point such as a door anchor ([DemoMotion.bandAnchor]).
enum BandStyle { underFeet, betweenHands, anchored }

/// How the figure is placed vertically each frame.
enum DemoAnchor {
  /// Lowest body point rests on the floor (standing, lying, planks).
  lowest,

  /// Near hand fixed at [DemoMotion.anchorY] (hanging from a bar).
  hands,

  /// Hip fixed at the pose's `hipY` (machines and seats).
  fixed,
}

enum DemoPlayback {
  /// Out and back with a short hold at each end — a rep.
  pingPong,

  /// Through every frame and wrap to the first, with holds (sequences).
  sequence,

  /// Smooth, continuous loop with no holds (gait, pedalling).
  cycle,
}

enum DemoProp {
  barbell,
  dumbbell,
  kettlebell,
  bench,
  benchProne,
  seat,
  pullupBar,
  cable,
  legPress,
  bike,
  erg,
  rope,
  treadmill,
  mat,
}

class DemoMotion {
  const DemoMotion({
    required this.frames,
    this.view = DemoView.side,
    this.anchor = DemoAnchor.lowest,
    this.anchorY = -1.0,
    this.period = const Duration(milliseconds: 2800),
    this.playback = DemoPlayback.pingPong,
    this.props = const {},
    this.cableAnchor,
    this.generator,
    this.alternate,
    this.platform,
    this.platformStyle = PlatformStyle.box,
    this.band,
    this.bandAnchor,
  });

  final List<DemoPose> frames;
  final DemoView view;
  final DemoAnchor anchor;
  final double anchorY;
  final Duration period;
  final DemoPlayback playback;
  final Set<DemoProp> props;

  /// Pulley position in body units, for [DemoProp.cable].
  final Offset? cableAnchor;

  /// Computes the pose directly instead of interpolating [frames].
  final DemoPose Function(double phase)? generator;

  /// Far-side limbs run half a cycle behind the near side (walking, climbers).
  /// Defaults to true for [DemoPlayback.cycle]; jumping jacks turn it off so
  /// both sides move together.
  final bool? alternate;

  /// A box, chair, table or wall in body units (ground at y = 0).
  final Rect? platform;
  final PlatformStyle platformStyle;

  final BandStyle? band;
  final Offset? bandAnchor;

  bool get _alternates => alternate ?? (playback == DemoPlayback.cycle || generator != null);

  /// Near-side pose at [phase] in 0..1.
  List<double> _sample(double phase) {
    if (generator != null) return generator!(phase % 1)._vec();
    final f = frames;
    if (f.length == 1) return f.first._vec();
    final p = phase % 1;

    switch (playback) {
      case DemoPlayback.pingPong:
        // hold 10% · go 40% · hold 10% · return 40%
        final path = [...f, ...f.reversed.skip(1)];
        final legs = path.length - 1;
        final half = legs / 2;
        double t;
        if (p < 0.1) {
          t = 0;
        } else if (p < 0.5) {
          t = (p - 0.1) / 0.4 * half;
        } else if (p < 0.6) {
          t = half;
        } else {
          t = half + (p - 0.6) / 0.4 * half;
        }
        final i = t.floor().clamp(0, legs - 1);
        return _lerp(path[i]._vec(), path[i + 1]._vec(), _ease(t - i));

      case DemoPlayback.sequence:
        final n = f.length;
        final seg = p * n;
        final i = seg.floor() % n;
        final local = seg - seg.floor();
        // Hold the first 25% of each segment so each position reads.
        final t = local < 0.25 ? 0.0 : (local - 0.25) / 0.75;
        return _lerp(f[i]._vec(), f[(i + 1) % n]._vec(), _ease(t));

      case DemoPlayback.cycle:
        final n = f.length;
        final seg = p * n;
        final i = seg.floor() % n;
        final t = seg - seg.floor();
        final a = f[(i - 1 + n) % n]._vec();
        final b = f[i]._vec();
        final c = f[(i + 1) % n]._vec();
        final d = f[(i + 2) % n]._vec();
        return [for (var k = 0; k < b.length; k++) _catmull(a[k], b[k], c[k], d[k], t)];
    }
  }

  /// Full pose at [phase], with far-side limbs resolved.
  DemoPose poseAt(double phase) {
    final near = _sample(phase);
    if (_alternates) {
      final far = _sample(phase + 0.5);
      for (var k = 8; k <= 12; k++) {
        near[k] = far[k - 5];
      }
    }
    return DemoPose._fromVec(near);
  }

  static double _ease(double t) => t * t * (3 - 2 * t);

  static List<double> _lerp(List<double> a, List<double> b, double t) => [
    for (var k = 0; k < a.length; k++) a[k] + (b[k] - a[k]) * t,
  ];

  static double _catmull(double p0, double p1, double p2, double p3, double t) {
    final t2 = t * t, t3 = t2 * t;
    return 0.5 *
        ((2 * p1) +
            (-p0 + p2) * t +
            (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 +
            (-p0 + 3 * p1 - 3 * p2 + p3) * t3);
  }
}

// ----------------------------------------------------------------- skeleton

Offset _dir(double a) => Offset(math.sin(a), math.cos(a));
Offset _up(double t) => Offset(math.sin(t), -math.cos(t));

/// Joint positions for one frame, in body units, already anchored.
class _Skeleton {
  _Skeleton(this.pose, DemoMotion m) {
    final p = pose;
    final front = m.view == DemoView.front;

    hip = Offset(p.hipX, 0);
    final tDir = _up(p.torso);
    shoulder = hip + tDir * _L.torso;
    head = shoulder + tDir * (_L.neck + _L.head);

    Offset limbs(Offset root, double a, double b, double la, double lb, List<Offset> out) {
      final mid = root + _dir(a) * la;
      out.add(mid);
      return mid + _dir(b) * lb;
    }

    if (front) {
      // Near = viewer's left = figure's right (+x); far mirrored.
      // Shoulder and hip lines stay perpendicular to the spine, so a tilted
      // front view (side plank) keeps the body rigid.
      final perp = Offset(math.cos(p.torso), math.sin(p.torso));
      shoulderN = shoulder + perp * _L.shoulderHalf;
      shoulderF = shoulder - perp * _L.shoulderHalf;
      hipN = hip + perp * _L.hipHalf;
      hipF = hip - perp * _L.hipHalf;
      final e = <Offset>[];
      handN = limbs(shoulderN, p.arm, p.forearm, _L.upperArm, _L.forearm, e);
      handF = limbs(
        shoulderF,
        -(p.armB ?? p.arm),
        -(p.forearmB ?? p.forearm),
        _L.upperArm,
        _L.forearm,
        e,
      );
      elbowN = e[0];
      elbowF = e[1];
      final k = <Offset>[];
      footN = limbs(hipN, p.thigh, p.shin, _L.thigh, _L.shin, k);
      footF = limbs(hipF, -(p.thighB ?? p.thigh), -(p.shinB ?? p.shin), _L.thigh, _L.shin, k);
      kneeN = k[0];
      kneeF = k[1];
      toeN = footN + const Offset(0.02, 0.01);
      toeF = footF - const Offset(0.02, -0.01);
    } else {
      shoulderN = shoulderF = shoulder;
      hipN = hipF = hip;
      final e = <Offset>[];
      handN = limbs(shoulder, p.arm, p.forearm, _L.upperArm, _L.forearm, e);
      handF = limbs(shoulder, p.armB ?? p.arm, p.forearmB ?? p.forearm, _L.upperArm, _L.forearm, e);
      elbowN = e[0];
      elbowF = e[1];
      final k = <Offset>[];
      footN = limbs(hip, p.thigh, p.shin, _L.thigh, _L.shin, k);
      footF = limbs(hip, p.thighB ?? p.thigh, p.shinB ?? p.shin, _L.thigh, _L.shin, k);
      kneeN = k[0];
      kneeF = k[1];
      toeN = footN + _dir(p.foot) * _L.foot;
      toeF = footF + _dir(p.footB ?? p.foot) * _L.foot;
    }

    // ---- anchor ----
    double dy;
    switch (m.anchor) {
      case DemoAnchor.lowest:
        final low = [
          footN,
          footF,
          toeN,
          toeF,
          kneeN,
          kneeF,
          handN,
          handF,
          hip,
          shoulder,
        ].map((o) => o.dy).reduce(math.max);
        final headLow = head.dy + _L.head;
        dy = -math.max(low, headLow) - p.lift;
      case DemoAnchor.hands:
        dy = m.anchorY - handN.dy;
      case DemoAnchor.fixed:
        dy = p.hipY - hip.dy;
    }
    final s = Offset(0, dy);
    for (final f in _fields) {
      f.set(this, f.get(this) + s);
    }
  }

  final DemoPose pose;
  late Offset hip, shoulder, head;
  late Offset shoulderN, shoulderF, hipN, hipF;
  late Offset elbowN, elbowF, handN, handF;
  late Offset kneeN, kneeF, footN, footF, toeN, toeF;

  static final _fields = <({Offset Function(_Skeleton) get, void Function(_Skeleton, Offset) set})>[
    (get: (s) => s.hip, set: (s, o) => s.hip = o),
    (get: (s) => s.shoulder, set: (s, o) => s.shoulder = o),
    (get: (s) => s.head, set: (s, o) => s.head = o),
    (get: (s) => s.shoulderN, set: (s, o) => s.shoulderN = o),
    (get: (s) => s.shoulderF, set: (s, o) => s.shoulderF = o),
    (get: (s) => s.hipN, set: (s, o) => s.hipN = o),
    (get: (s) => s.hipF, set: (s, o) => s.hipF = o),
    (get: (s) => s.elbowN, set: (s, o) => s.elbowN = o),
    (get: (s) => s.elbowF, set: (s, o) => s.elbowF = o),
    (get: (s) => s.handN, set: (s, o) => s.handN = o),
    (get: (s) => s.handF, set: (s, o) => s.handF = o),
    (get: (s) => s.kneeN, set: (s, o) => s.kneeN = o),
    (get: (s) => s.kneeF, set: (s, o) => s.kneeF = o),
    (get: (s) => s.footN, set: (s, o) => s.footN = o),
    (get: (s) => s.footF, set: (s, o) => s.footF = o),
    (get: (s) => s.toeN, set: (s, o) => s.toeN = o),
    (get: (s) => s.toeF, set: (s, o) => s.toeF = o),
  ];

  Iterable<Offset> get points => [
    for (final f in _fields) f.get(this),
    head - const Offset(0, _L.head),
    head + const Offset(_L.head, 0),
    head - const Offset(_L.head, 0),
  ];
}

// ---------------------------------------------------------------------- IK

/// Two-bone inverse kinematics from [root] to [target]. [bend] chooses which
/// way the middle joint folds: +1 rotates it toward +x from the root→target
/// line (knees forward), -1 the other way (elbows back). Out-of-reach targets
/// straighten the limb toward them.
(double, double) _ik(Offset root, Offset target, double l1, double l2, int bend) {
  final d = target - root;
  final dist = d.distance.clamp(0.0001, l1 + l2 - 0.0001);
  final base = math.atan2(d.dx, d.dy);
  final cosA = (l1 * l1 + dist * dist - l2 * l2) / (2 * l1 * dist);
  final upper = base + bend * math.acos(cosA.clamp(-1.0, 1.0));
  final joint = root + _dir(upper) * l1;
  final end = root + d / d.distance * dist;
  final lower = math.atan2(end.dx - joint.dx, end.dy - joint.dy);
  return (upper, lower);
}

/// Builds a pose from where the hands and feet should *be* rather than from
/// joint angles: give the hip position and torso lean, then any of [hand],
/// [handB], [foot], [footB] (ankle) in body units with the ground at y = 0.
/// Limbs without a target use the explicit angles. Use with
/// [DemoAnchor.fixed] so planted hands and feet stay exactly planted.
DemoPose solvePose({
  required Offset hip,
  required double torso,
  Offset? hand,
  Offset? handB,
  Offset? foot,
  Offset? footB,
  double arm = 0,
  double forearm = 0,
  double thigh = 0,
  double shin = 0,
  double? armB,
  double? forearmB,
  double? thighB,
  double? shinB,
  double footAngle = math.pi / 2,
  double? footAngleB,
  int elbow = -1,
  int knee = 1,
  double lift = 0,
}) {
  final shoulder = hip + _up(torso) * _L.torso;
  var a = arm, f = forearm, t = thigh, sh = shin;
  double? aB = armB, fB = forearmB, tB = thighB, sB = shinB;
  if (hand != null) (a, f) = _ik(shoulder, hand, _L.upperArm, _L.forearm, elbow);
  if (handB != null) {
    final r = _ik(shoulder, handB, _L.upperArm, _L.forearm, elbow);
    aB = r.$1;
    fB = r.$2;
  }
  if (foot != null) (t, sh) = _ik(hip, foot, _L.thigh, _L.shin, knee);
  if (footB != null) {
    final r = _ik(hip, footB, _L.thigh, _L.shin, knee);
    tB = r.$1;
    sB = r.$2;
  }
  return DemoPose(
    hipX: hip.dx,
    hipY: hip.dy,
    torso: torso,
    arm: a,
    forearm: f,
    thigh: t,
    shin: sh,
    foot: footAngle,
    armB: aB,
    forearmB: fB,
    thighB: tB,
    shinB: sB,
    footB: footAngleB,
    lift: lift,
  );
}

// ------------------------------------------------------------------ library

const _pi = math.pi;

/// Pedalling: the foot follows the crank circle; knee angle by two-bone IK.
DemoPose _pedal(double phase) {
  const crank = Offset(0.15, 0.34);
  const r = 0.075;
  final a = phase * 2 * _pi;
  final foot = crank + Offset(math.cos(a), math.sin(a)) * r;
  final d = foot.distance.clamp(0.05, _L.thigh + _L.shin - 0.001);
  final base = math.atan2(foot.dx, foot.dy);
  final cosA = (_L.thigh * _L.thigh + d * d - _L.shin * _L.shin) / (2 * _L.thigh * d);
  final thigh = base + math.acos(cosA.clamp(-1.0, 1.0));
  final knee = _dir(thigh) * _L.thigh;
  final shin = math.atan2(foot.dx - knee.dx, foot.dy - knee.dy);
  return DemoPose(
    hipY: -0.5,
    torso: 0.85,
    arm: 1.15,
    forearm: 1.35,
    thigh: thigh,
    shin: shin,
    foot: _pi / 2 + 0.25 * math.sin(a),
  );
}

abstract final class ExerciseDemos {
  static DemoMotion? byId(String id) => all[id];

  static final Map<String, DemoMotion> all = {
    ...homeDemos,
    ...gearDemos,
    // ---------------------------------------------------------------- chest
    'bench_press': const DemoMotion(
      props: {DemoProp.barbell, DemoProp.bench},
      frames: [
        DemoPose(torso: -_pi / 2, thigh: 1.15, shin: 0.15, arm: _pi, forearm: _pi),
        DemoPose(torso: -_pi / 2, thigh: 1.15, shin: 0.15, arm: 0.55, forearm: _pi - 0.15),
      ],
    ),
    'incline_press': const DemoMotion(
      props: {DemoProp.dumbbell, DemoProp.bench},
      frames: [
        DemoPose(torso: -0.9, thigh: 1.4, shin: 0.1, arm: 2.45, forearm: 2.45),
        DemoPose(torso: -0.9, thigh: 1.4, shin: 0.1, arm: 0.75, forearm: 2.75),
      ],
    ),
    'cable_fly': const DemoMotion(
      view: DemoView.front,
      props: {DemoProp.cable},
      cableAnchor: Offset(0.42, -0.92),
      frames: [
        DemoPose(arm: 1.75, forearm: 1.55, thigh: 0.08, shin: 0.02),
        DemoPose(arm: 0.35, forearm: -0.35, thigh: 0.08, shin: 0.02),
      ],
    ),
    'pushup': const DemoMotion(
      props: {DemoProp.mat},
      frames: [
        DemoPose(torso: 1.33, thigh: -1.33, shin: -1.33, arm: 0.05, forearm: 0.05, foot: 2.6),
        DemoPose(torso: 1.5, thigh: -1.5, shin: -1.5, arm: -1.85, forearm: 0.45, foot: 2.6),
      ],
    ),

    // ----------------------------------------------------------------- back
    'deadlift': const DemoMotion(
      period: Duration(milliseconds: 3000),
      props: {DemoProp.barbell},
      frames: [
        DemoPose(torso: 0.03),
        DemoPose(torso: 1.0, thigh: 1.0, shin: -0.25, arm: 0.04, forearm: 0.04),
      ],
    ),
    'pullup': const DemoMotion(
      anchor: DemoAnchor.hands,
      props: {DemoProp.pullupBar},
      frames: [
        DemoPose(torso: 0.05, arm: _pi - 0.1, forearm: _pi - 0.05, thigh: 0.2, shin: -0.6),
        DemoPose(torso: -0.1, arm: 0.3, forearm: _pi - 0.25, thigh: 0.3, shin: -0.5),
      ],
    ),
    'barbell_row': const DemoMotion(
      props: {DemoProp.barbell},
      frames: [
        DemoPose(torso: 1.15, thigh: 0.4, shin: -0.25),
        DemoPose(torso: 1.15, thigh: 0.4, shin: -0.25, arm: -1.05, forearm: 0.15),
      ],
    ),
    'lat_pulldown': const DemoMotion(
      anchor: DemoAnchor.fixed,
      props: {DemoProp.seat, DemoProp.cable},
      cableAnchor: Offset(0.05, -1.25),
      frames: [
        DemoPose(
          hipY: -0.33,
          torso: -0.12,
          thigh: 1.5,
          shin: 0.05,
          arm: _pi - 0.1,
          forearm: _pi - 0.1,
        ),
        DemoPose(hipY: -0.33, torso: -0.25, thigh: 1.5, shin: 0.05, arm: 0.2, forearm: _pi - 0.3),
      ],
    ),
    'seated_row': const DemoMotion(
      anchor: DemoAnchor.fixed,
      props: {DemoProp.seat, DemoProp.cable},
      cableAnchor: Offset(0.72, -0.5),
      frames: [
        DemoPose(
          hipY: -0.12,
          torso: 0.4,
          thigh: 1.4,
          shin: 1.25,
          arm: 1.5,
          forearm: 1.55,
          foot: _pi,
        ),
        DemoPose(
          hipY: -0.12,
          torso: -0.05,
          thigh: 1.4,
          shin: 1.25,
          arm: -0.55,
          forearm: 1.5,
          foot: _pi,
        ),
      ],
    ),

    // ----------------------------------------------------------------- legs
    'squat': const DemoMotion(
      props: {DemoProp.barbell},
      frames: [
        DemoPose(torso: 0.12, arm: -1.75, forearm: 2.0),
        DemoPose(torso: 0.75, arm: -1.3, forearm: 1.7, thigh: 1.45, shin: -0.55),
      ],
    ),
    'leg_press': const DemoMotion(
      anchor: DemoAnchor.fixed,
      props: {DemoProp.bench, DemoProp.legPress},
      frames: [
        DemoPose(
          hipY: -0.3,
          torso: -1.05,
          arm: 0.5,
          forearm: 1.1,
          thigh: 1.95,
          shin: 1.85,
          foot: 2.9,
        ),
        DemoPose(
          hipY: -0.3,
          torso: -1.05,
          arm: 0.5,
          forearm: 1.1,
          thigh: 2.75,
          shin: 1.15,
          foot: 2.6,
        ),
      ],
    ),
    'rdl': const DemoMotion(
      period: Duration(milliseconds: 3200),
      props: {DemoProp.barbell},
      frames: [
        DemoPose(torso: 0.03, thigh: 0.05, shin: -0.03),
        DemoPose(torso: 1.25, thigh: 0.3, shin: -0.12, arm: 0.02, forearm: 0.02),
      ],
    ),
    'lunge': const DemoMotion(
      props: {DemoProp.dumbbell},
      frames: [
        DemoPose(torso: 0.04, thigh: 0.38, shin: -0.02, thighB: -0.38, shinB: -0.38, footB: 2.4),
        DemoPose(torso: 0.06, thigh: 1.45, shin: -0.05, thighB: -0.2, shinB: -1.4, footB: 2.7),
      ],
    ),
    'leg_curl': const DemoMotion(
      anchor: DemoAnchor.fixed,
      props: {DemoProp.benchProne},
      frames: [
        DemoPose(hipY: -0.42, torso: _pi / 2, thigh: -_pi / 2, shin: -1.55, arm: 0.6, forearm: 0.2),
        DemoPose(hipY: -0.42, torso: _pi / 2, thigh: -_pi / 2, shin: -3.3, arm: 0.6, forearm: 0.2),
      ],
    ),
    'calf_raise': const DemoMotion(
      period: Duration(milliseconds: 2200),
      props: {DemoProp.dumbbell},
      frames: [
        DemoPose(foot: _pi / 2 - 0.15),
        DemoPose(foot: 2.35),
      ],
    ),

    // ------------------------------------------------------------ shoulders
    'ohp': const DemoMotion(
      props: {DemoProp.barbell},
      frames: [
        DemoPose(arm: 0.25, forearm: _pi - 0.15),
        DemoPose(arm: _pi - 0.08, forearm: _pi - 0.05),
      ],
    ),
    'lateral_raise': const DemoMotion(
      view: DemoView.front,
      props: {DemoProp.dumbbell},
      frames: [DemoPose(arm: 0.12, forearm: 0.15), DemoPose(arm: 1.5, forearm: 1.6)],
    ),
    'face_pull': const DemoMotion(
      props: {DemoProp.cable},
      cableAnchor: Offset(0.7, -0.78),
      frames: [
        DemoPose(torso: -0.05, arm: 1.6, forearm: 1.62),
        DemoPose(torso: -0.08, arm: -1.6, forearm: 2.35),
      ],
    ),

    // ----------------------------------------------------------------- arms
    'curl': const DemoMotion(
      period: Duration(milliseconds: 2400),
      props: {DemoProp.dumbbell},
      frames: [DemoPose(arm: 0.05, forearm: 0.1), DemoPose(arm: 0.15, forearm: 2.65)],
    ),
    'pushdown': const DemoMotion(
      period: Duration(milliseconds: 2400),
      props: {DemoProp.cable},
      cableAnchor: Offset(0.2, -1.02),
      frames: [
        DemoPose(torso: 0.15, arm: 0.12, forearm: 2.2),
        DemoPose(torso: 0.15, arm: 0.12, forearm: 0.12),
      ],
    ),
    'skullcrusher': const DemoMotion(
      props: {DemoProp.barbell, DemoProp.bench},
      frames: [
        DemoPose(torso: -_pi / 2, thigh: 1.15, shin: 0.15, arm: 3.35, forearm: 3.35),
        DemoPose(torso: -_pi / 2, thigh: 1.15, shin: 0.15, arm: 3.35, forearm: 4.55),
      ],
    ),

    // ----------------------------------------------------------------- core
    'plank': const DemoMotion(
      period: Duration(milliseconds: 4000),
      props: {DemoProp.mat},
      frames: [
        DemoPose(torso: 1.42, thigh: -1.42, shin: -1.42, arm: 0, forearm: _pi / 2, foot: 2.6),
        DemoPose(torso: 1.38, thigh: -1.38, shin: -1.38, arm: 0.02, forearm: _pi / 2, foot: 2.6),
      ],
    ),
    'hanging_leg_raise': const DemoMotion(
      anchor: DemoAnchor.hands,
      props: {DemoProp.pullupBar},
      frames: [
        DemoPose(arm: _pi - 0.05, forearm: _pi - 0.03, thigh: 0.05, shin: 0.02),
        DemoPose(torso: -0.15, arm: _pi - 0.2, forearm: _pi - 0.15, thigh: 1.7, shin: 1.55),
      ],
    ),
    'cable_crunch': const DemoMotion(
      props: {DemoProp.cable, DemoProp.mat},
      cableAnchor: Offset(0.05, -1.05),
      frames: [
        DemoPose(torso: 0.3, arm: 2.5, forearm: -1.2, thigh: 0, shin: -_pi / 2, foot: _pi),
        DemoPose(torso: 1.25, arm: 3.45, forearm: -0.25, thigh: 0.05, shin: -_pi / 2, foot: _pi),
      ],
    ),

    // --------------------------------------------------------------- cardio
    'run': const DemoMotion(
      playback: DemoPlayback.cycle,
      period: Duration(milliseconds: 760),
      props: {DemoProp.treadmill},
      frames: [
        DemoPose(torso: 0.2, thigh: 0.95, shin: 0.15, arm: -0.65, forearm: 0.9, foot: 1.7),
        DemoPose(torso: 0.2, thigh: 0.25, shin: -0.15, arm: -0.1, forearm: 1.45, foot: 1.5),
        DemoPose(torso: 0.2, thigh: -0.5, shin: -0.35, arm: 0.55, forearm: 2.0, foot: 2.1),
        DemoPose(torso: 0.2, thigh: -0.15, shin: -1.65, arm: 0.2, forearm: 1.75, foot: 2.6),
      ],
    ),
    'walk': const DemoMotion(
      playback: DemoPlayback.cycle,
      period: Duration(milliseconds: 1200),
      props: {DemoProp.treadmill},
      frames: [
        DemoPose(torso: 0.12, thigh: 0.42, shin: 0.05, arm: -0.35, forearm: 0.05, foot: 1.35),
        DemoPose(torso: 0.12, thigh: 0.1, shin: -0.05, arm: -0.05, forearm: 0.3, foot: 1.55),
        DemoPose(torso: 0.12, thigh: -0.35, shin: -0.15, arm: 0.35, forearm: 0.7, foot: 2.0),
        DemoPose(torso: 0.12, thigh: -0.1, shin: -0.65, arm: 0.1, forearm: 0.4, foot: 2.2),
      ],
    ),
    'cycle': const DemoMotion(
      anchor: DemoAnchor.fixed,
      playback: DemoPlayback.cycle,
      period: Duration(milliseconds: 900),
      props: {DemoProp.bike},
      frames: [DemoPose()],
      generator: _pedal,
    ),
    'row_erg': const DemoMotion(
      anchor: DemoAnchor.fixed,
      playback: DemoPlayback.sequence,
      period: Duration(milliseconds: 2600),
      props: {DemoProp.erg},
      frames: [
        // catch
        DemoPose(
          hipX: 0.2,
          hipY: -0.1,
          torso: 0.4,
          thigh: 2.35,
          shin: 0.45,
          arm: 1.45,
          forearm: 1.5,
          foot: 1.9,
        ),
        // legs drive
        DemoPose(
          hipX: 0.02,
          hipY: -0.1,
          torso: 0.3,
          thigh: 1.8,
          shin: 1.25,
          arm: 1.5,
          forearm: 1.55,
          foot: 2.6,
        ),
        // finish
        DemoPose(
          hipX: -0.04,
          hipY: -0.1,
          torso: -0.35,
          thigh: 1.6,
          shin: 1.55,
          arm: -0.6,
          forearm: 1.45,
          foot: 2.9,
        ),
        // recover
        DemoPose(
          hipX: 0.0,
          hipY: -0.1,
          torso: 0.35,
          thigh: 1.65,
          shin: 1.5,
          arm: 1.4,
          forearm: 1.45,
          foot: 2.85,
        ),
      ],
    ),
    'jump_rope': const DemoMotion(
      playback: DemoPlayback.cycle,
      period: Duration(milliseconds: 520),
      props: {DemoProp.rope},
      frames: [
        DemoPose(arm: 0.35, forearm: 1.1, thigh: 0.05, shin: -0.1, foot: 2.3, lift: 0.06),
        DemoPose(arm: 0.35, forearm: 1.15, thigh: 0.18, shin: -0.2, foot: 1.7),
      ],
    ),
    'burpee': const DemoMotion(
      playback: DemoPlayback.sequence,
      period: Duration(milliseconds: 3600),
      props: {DemoProp.mat},
      frames: [
        DemoPose(hipX: 0.0),
        DemoPose(
          hipX: 0.0,
          torso: 1.0,
          thigh: 1.7,
          shin: -0.55,
          arm: 0.35,
          forearm: 0.1,
          foot: 1.9,
        ),
        DemoPose(
          hipX: -0.2,
          torso: 1.38,
          thigh: -1.38,
          shin: -1.38,
          arm: 0.05,
          forearm: 0.05,
          foot: 2.6,
        ),
        DemoPose(
          hipX: 0.0,
          torso: 1.0,
          thigh: 1.7,
          shin: -0.55,
          arm: 0.35,
          forearm: 0.1,
          foot: 1.9,
        ),
        DemoPose(hipX: 0.0, arm: _pi - 0.1, forearm: _pi - 0.05, foot: 2.3, lift: 0.1),
      ],
    ),
    'kb_swing': const DemoMotion(
      period: Duration(milliseconds: 1700),
      props: {DemoProp.kettlebell},
      frames: [
        DemoPose(torso: 1.1, thigh: 0.55, shin: -0.25, arm: -0.35, forearm: -0.4),
        DemoPose(torso: -0.04, arm: 1.55, forearm: 1.6),
      ],
    ),
  };
}

// ------------------------------------------------------------------ painting

/// Which body segments to tint for a set of muscles.
class _Highlights {
  _Highlights(List<Muscle> primary, List<Muscle> secondary) {
    void mark(List<Muscle> list, int level) {
      for (final m in list) {
        final seg = switch (m) {
          Muscle.chest ||
          Muscle.abs ||
          Muscle.obliques ||
          Muscle.lats ||
          Muscle.upperBack ||
          Muscle.lowerBack ||
          Muscle.traps => 'torso',
          Muscle.frontDelts || Muscle.sideDelts || Muscle.rearDelts => 'delt',
          Muscle.biceps || Muscle.triceps => 'upperArm',
          Muscle.forearms => 'forearm',
          Muscle.glutes || Muscle.hipFlexors => 'glute',
          Muscle.quads || Muscle.hamstrings || Muscle.adductors => 'thigh',
          Muscle.calves => 'shin',
        };
        levels[seg] = math.max(levels[seg] ?? 0, level);
      }
    }

    mark(secondary, 1);
    mark(primary, 2);
  }

  final levels = <String, int>{};
  int of(String seg) => levels[seg] ?? 0;
}

class ExerciseDemoPainter extends CustomPainter {
  ExerciseDemoPainter({
    required this.motion,
    required this.progress,
    required this.accent,
    required this.dark,
    List<Muscle> primary = const [],
    List<Muscle> secondary = const [],
  }) : _hl = _Highlights(primary, secondary),
       super(repaint: progress);

  final DemoMotion motion;
  final ValueListenable<double> progress;
  final Color accent;
  final bool dark;
  final _Highlights _hl;

  static final _boundsCache = Expando<Rect>();

  /// Bounds of the whole loop, so the camera never moves or rescales.
  Rect _bounds() {
    final cached = _boundsCache[motion];
    if (cached != null) return cached;
    var r = Rect.zero;
    var first = true;
    for (var i = 0; i < 24; i++) {
      final s = _Skeleton(motion.poseAt(i / 24), motion);
      for (final p in [...s.points, ..._propPoints(s)]) {
        if (first) {
          r = Rect.fromLTWH(p.dx, p.dy, 0, 0);
          first = false;
        } else {
          r = r.expandToInclude(Rect.fromLTWH(p.dx, p.dy, 0, 0));
        }
      }
    }
    if (motion.anchor != DemoAnchor.hands) {
      r = r.expandToInclude(Rect.fromLTWH(r.left, 0, 0, 0.02));
    }
    _boundsCache[motion] = r;
    return r;
  }

  List<Offset> _propPoints(_Skeleton s) => [
    if (motion.platform != null) ...[
      motion.platform!.topLeft,
      motion.platform!.bottomRight,
      if (motion.platformStyle == PlatformStyle.chair)
        motion.platform!.topLeft - const Offset(0, 0.32),
    ],
    if (motion.props.contains(DemoProp.barbell)) ...[
      s.handN + const Offset(0.1, 0.1),
      s.handN - const Offset(0.1, 0.1),
    ],
    if (motion.cableAnchor != null) ...[
      motion.cableAnchor!,
      if (motion.view == DemoView.front) Offset(-motion.cableAnchor!.dx, motion.cableAnchor!.dy),
      Offset(motion.cableAnchor!.dx, 0),
    ],
    ?motion.bandAnchor,
    if (motion.props.contains(DemoProp.pullupBar)) ...[
      s.handN + const Offset(0.22, -0.04),
      s.handN - const Offset(0.22, 0.04),
    ],
    if (motion.props.contains(DemoProp.bike)) ...[
      s.hip + const Offset(0.62, 0.42),
      s.hip + const Offset(-0.2, 0.5),
    ],
    if (motion.props.contains(DemoProp.erg)) ...[const Offset(-0.3, 0), const Offset(0.82, -0.2)],
    if (motion.props.contains(DemoProp.legPress)) s.toeN + const Offset(0.12, -0.12),
    if (motion.props.contains(DemoProp.rope)) ...[
      s.hip + const Offset(0.24, 0),
      s.hip - const Offset(0.24, 0),
      s.hip - const Offset(0, 0.72),
    ],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final b = _bounds();
    const pad = 0.1;
    final scale = math.min(
      size.width * (1 - pad * 2) / math.max(b.width, 0.3),
      size.height * (1 - pad * 2) / math.max(b.height, 0.3),
    );
    canvas.save();
    canvas.translate(size.width / 2 - b.center.dx * scale, size.height / 2 - b.center.dy * scale);
    canvas.scale(scale);

    final phase = progress.value;
    final s = _Skeleton(motion.poseAt(phase), motion);

    final ink = dark ? const Color(0xFFF2F2F2) : const Color(0xFF2B2B2B);
    final inkFar = dark ? const Color(0xFF707070) : const Color(0xFFA6A6A6);
    final propC = dark ? const Color(0xFF909090) : const Color(0xFF6E6E6E);
    final hot = accent;
    final warm = Color.lerp(ink, accent, 0.55)!;

    Color tint(String seg, {bool far = false}) {
      final lvl = _hl.of(seg);
      if (far) {
        return lvl == 0 ? inkFar : Color.lerp(inkFar, accent, lvl == 2 ? 0.55 : 0.3)!;
      }
      return switch (lvl) {
        2 => hot,
        1 => warm,
        _ => ink,
      };
    }

    Paint stroke(Color c, double w) => Paint()
      ..color = c
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    // ---- floor ----
    if (motion.anchor != DemoAnchor.hands) {
      canvas.drawLine(
        Offset(b.left - 0.2, 0.012),
        Offset(b.right + 0.2, 0.012),
        stroke(propC.withValues(alpha: 0.35), 0.006),
      );
    }

    _paintPropsBehind(canvas, s, phase, propC, stroke);

    // ---- far limbs ----
    final front = motion.view == DemoView.front;
    void leg(Offset hip, Offset knee, Offset foot, Offset toe, {required bool far}) {
      canvas.drawLine(hip, knee, stroke(tint('thigh', far: far), 0.072));
      canvas.drawLine(knee, foot, stroke(tint('shin', far: far), 0.056));
      canvas.drawLine(foot, toe, stroke(far ? inkFar : ink, 0.036));
    }

    void arm(Offset sh, Offset el, Offset hand, {required bool far}) {
      canvas.drawLine(sh, el, stroke(tint('upperArm', far: far), 0.052));
      canvas.drawLine(el, hand, stroke(tint('forearm', far: far), 0.044));
      canvas.drawCircle(hand, 0.026, Paint()..color = far ? inkFar : ink);
    }

    // A bar racked on the back or pressed past the face sits behind the head
    // in a side view; draw it first so the head stays visible.
    final barBehind =
        !front && motion.props.contains(DemoProp.barbell) && (s.handN - s.head).distance < 0.17;
    if (barBehind) _paintBarbell(canvas, s, propC, stroke);

    if (!front) {
      leg(s.hipF, s.kneeF, s.footF, s.toeF, far: true);
      arm(s.shoulderF, s.elbowF, s.handF, far: true);
      _paintHandProp(canvas, s.handF, s.elbowF, propC, far: true);
    }

    // ---- torso + head ----
    if (front) {
      final torso = Path()
        ..moveTo(s.shoulderN.dx + 0.02, s.shoulderN.dy)
        ..lineTo(s.shoulderF.dx - 0.02, s.shoulderF.dy)
        ..lineTo(s.hipF.dx - 0.01, s.hipF.dy)
        ..lineTo(s.hipN.dx + 0.01, s.hipN.dy)
        ..close();
      canvas.drawPath(
        torso,
        Paint()
          ..color = tint('torso')
          ..style = PaintingStyle.fill
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.drawPath(torso, stroke(tint('torso'), 0.05)..strokeJoin = StrokeJoin.round);
      leg(s.hipF, s.kneeF, s.footF, s.toeF, far: false);
      leg(s.hipN, s.kneeN, s.footN, s.toeN, far: false);
    } else {
      canvas.drawLine(s.hip, s.shoulder, stroke(tint('torso'), 0.1));
      if (_hl.of('glute') > 0) {
        canvas.drawCircle(s.hip, 0.05, Paint()..color = tint('glute'));
      }
    }
    final neckBase = s.shoulder + (s.head - s.shoulder) * 0.3;
    canvas.drawLine(neckBase, s.head, stroke(ink, 0.04));
    canvas.drawCircle(s.head, _L.head, Paint()..color = ink);

    // ---- near limbs ----
    if (!front) leg(s.hipN, s.kneeN, s.footN, s.toeN, far: false);
    if (front) {
      arm(s.shoulderF, s.elbowF, s.handF, far: false);
      _paintHandProp(canvas, s.handF, s.elbowF, propC, far: false);
    }
    arm(s.shoulderN, s.elbowN, s.handN, far: false);

    // Delts as a dot on the shoulder joint.
    final d = _hl.of('delt');
    if (d > 0) {
      for (final sh in front ? [s.shoulderN, s.shoulderF] : [s.shoulder]) {
        canvas.drawCircle(sh, 0.04, Paint()..color = d == 2 ? hot : warm);
      }
    }

    _paintHandProp(canvas, s.handN, s.elbowN, propC, far: false);
    if (!barBehind) _paintBarbell(canvas, s, propC, stroke);
    _paintPropsFront(canvas, s, phase, propC, stroke);

    canvas.restore();
  }

  void _paintHandProp(Canvas canvas, Offset hand, Offset elbow, Color c, {required bool far}) {
    final props = motion.props;
    final col = far ? c.withValues(alpha: 0.6) : c;
    if (props.contains(DemoProp.dumbbell)) {
      if (motion.view == DemoView.front) {
        final r = RRect.fromRectAndRadius(
          Rect.fromCenter(center: hand, width: 0.11, height: 0.045),
          const Radius.circular(0.015),
        );
        canvas.drawRRect(r, Paint()..color = col);
      } else {
        canvas.drawCircle(hand, 0.042, Paint()..color = col);
        canvas.drawCircle(hand, 0.016, Paint()..color = col.withValues(alpha: 0.4));
      }
    }
    if (props.contains(DemoProp.kettlebell) && !far) {
      final down = (hand - elbow);
      final dirn = down / math.max(down.distance, 0.001);
      final bell = hand + dirn * 0.075;
      canvas.drawCircle(bell, 0.058, Paint()..color = col);
      canvas.drawCircle(
        hand + dirn * 0.02,
        0.025,
        Paint()
          ..color = col
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.014,
      );
    }
  }

  void _paintPropsBehind(
    Canvas canvas,
    _Skeleton s,
    double phase,
    Color c,
    Paint Function(Color, double) stroke,
  ) {
    final props = motion.props;
    final soft = c.withValues(alpha: 0.55);

    final plat = motion.platform;
    if (plat != null) {
      switch (motion.platformStyle) {
        case PlatformStyle.box:
          final r = RRect.fromRectAndRadius(plat, const Radius.circular(0.02));
          canvas.drawRRect(r, Paint()..color = soft.withValues(alpha: 0.35));
          canvas.drawLine(
            plat.topLeft + const Offset(0.01, 0),
            plat.topRight - const Offset(0.01, 0),
            stroke(c, 0.022),
          );
        case PlatformStyle.chair:
          canvas.drawLine(plat.topLeft, plat.topRight, stroke(c, 0.04));
          canvas.drawLine(
            plat.topLeft + const Offset(0.015, 0),
            Offset(plat.left + 0.015, 0),
            stroke(soft, 0.022),
          );
          canvas.drawLine(
            plat.topRight - const Offset(0.015, 0),
            Offset(plat.right - 0.015, 0),
            stroke(soft, 0.022),
          );
          canvas.drawLine(
            plat.topLeft + const Offset(0.015, 0),
            plat.topLeft + const Offset(0.015, -0.32),
            stroke(soft, 0.03),
          );
        case PlatformStyle.table:
          canvas.drawLine(plat.topLeft, plat.topRight, stroke(c, 0.035));
          canvas.drawLine(
            Offset(plat.right - 0.03, plat.top),
            Offset(plat.right - 0.03, 0),
            stroke(soft, 0.024),
          );
          canvas.drawLine(
            Offset(plat.left + 0.18, plat.top),
            Offset(plat.left + 0.18, 0),
            stroke(soft, 0.024),
          );
        case PlatformStyle.wall:
          canvas.drawRect(plat, Paint()..color = soft.withValues(alpha: 0.3));
          canvas.drawLine(plat.topRight, plat.bottomRight, stroke(c, 0.012));
      }
    }

    if (props.contains(DemoProp.mat)) {
      final xs = [s.footN.dx, s.footF.dx, s.handN.dx, s.toeN.dx, s.hip.dx];
      final l = xs.reduce(math.min) - 0.08, r = xs.reduce(math.max) + 0.1;
      canvas.drawRRect(
        RRect.fromLTRBR(l, -0.006, r, 0.012, const Radius.circular(0.01)),
        Paint()..color = accent.withValues(alpha: 0.28),
      );
    }

    if (props.contains(DemoProp.treadmill)) {
      final bounds = _bounds();
      final l = bounds.left - 0.1, r = bounds.right + 0.1;
      canvas.drawRRect(
        RRect.fromLTRBR(l, 0.0, r, 0.045, const Radius.circular(0.022)),
        Paint()..color = soft.withValues(alpha: 0.35),
      );
      // Moving belt marks.
      final shift = (phase * 0.24) % 0.12;
      for (var x = l + 0.04 - shift + 0.12; x < r - 0.03; x += 0.12) {
        canvas.drawLine(Offset(x, 0.022), Offset(x + 0.04, 0.022), stroke(c, 0.008));
      }
      // Console upright.
      canvas.drawLine(Offset(r - 0.02, 0.0), Offset(r - 0.12, -0.55), stroke(soft, 0.022));
      canvas.drawLine(Offset(r - 0.12, -0.55), Offset(r - 0.24, -0.55), stroke(soft, 0.03));
    }

    if (props.contains(DemoProp.bench) || props.contains(DemoProp.benchProne)) {
      final prone = props.contains(DemoProp.benchProne);
      final tDir = (s.shoulder - s.hip) / _L.torso;
      var n = Offset(tDir.dy, -tDir.dx);
      if (prone) n = -n;
      final start = prone ? s.kneeN : s.hip - tDir * 0.06;
      final end = s.shoulder + tDir * (prone ? 0.0 : 0.04);
      final a = start + n * 0.055, b2 = end + n * 0.055;
      canvas.drawLine(a, b2, stroke(c, 0.05));
      final mid = (a + b2) / 2;
      final lowest = math.max(a.dy, b2.dy);
      canvas.drawLine(Offset(mid.dx, lowest), Offset(mid.dx, 0), stroke(soft, 0.024));
      canvas.drawLine(Offset(mid.dx - 0.08, 0), Offset(mid.dx + 0.08, 0), stroke(soft, 0.02));
      // Upright seat under an inclined back pad.
      if (tDir.dy < -0.3 && !prone) {
        final seatL = s.hip + const Offset(-0.06, 0.05);
        canvas.drawLine(seatL, seatL + const Offset(0.16, 0), stroke(c, 0.045));
      }
    }

    if (props.contains(DemoProp.seat)) {
      final top = s.hip + const Offset(0, 0.055);
      canvas.drawLine(top - const Offset(0.08, 0), top + const Offset(0.08, 0), stroke(c, 0.045));
      canvas.drawLine(top, Offset(top.dx, 0), stroke(soft, 0.024));
      canvas.drawLine(Offset(top.dx - 0.08, 0), Offset(top.dx + 0.08, 0), stroke(soft, 0.02));
    }

    if (props.contains(DemoProp.pullupBar)) {
      final y = s.handN.dy - 0.01;
      canvas.drawLine(Offset(s.handN.dx - 0.22, y), Offset(s.handN.dx + 0.22, y), stroke(c, 0.03));
    }

    if (motion.cableAnchor != null) {
      final anchors = [
        motion.cableAnchor!,
        if (motion.view == DemoView.front) Offset(-motion.cableAnchor!.dx, motion.cableAnchor!.dy),
      ];
      for (final a in anchors) {
        canvas.drawLine(Offset(a.dx, a.dy - 0.05), Offset(a.dx, 0), stroke(soft, 0.03));
        canvas.drawCircle(a, 0.03, Paint()..color = c);
      }
    }

    if (props.contains(DemoProp.legPress)) {
      // Sled rails at ~45°.
      final toe = s.toeN;
      const axis = Offset(0.707, -0.707);
      canvas.drawLine(
        toe - axis * 0.35,
        toe + axis * 0.25,
        stroke(soft.withValues(alpha: 0.35), 0.02),
      );
    }

    if (props.contains(DemoProp.bike)) {
      final hip = s.hip;
      final crank = hip + const Offset(0.15, 0.34);
      final bar = s.handN + const Offset(0.02, 0.02);
      canvas.drawLine(
        hip + const Offset(-0.07, 0.04),
        hip + const Offset(0.08, 0.04),
        stroke(c, 0.04),
      );
      canvas.drawLine(hip + const Offset(0, 0.05), crank, stroke(soft, 0.03));
      canvas.drawLine(crank, bar + const Offset(0.02, 0.08), stroke(soft, 0.03));
      canvas.drawLine(bar + const Offset(0.02, 0.08), bar, stroke(soft, 0.025));
      canvas.drawLine(crank, Offset(crank.dx - 0.15, 0), stroke(soft, 0.03));
      canvas.drawLine(crank, Offset(crank.dx + 0.3, 0), stroke(soft, 0.03));
      canvas.drawCircle(
        crank + const Offset(0.28, -0.06),
        0.11,
        Paint()
          ..color = soft
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.02,
      );
      canvas.drawCircle(crank, 0.075, stroke(c.withValues(alpha: 0.4), 0.01));
    }

    if (props.contains(DemoProp.erg)) {
      final railY = s.hip.dy + 0.055;
      canvas.drawLine(Offset(-0.28, railY), Offset(0.7, railY), stroke(soft, 0.03));
      canvas.drawLine(Offset(-0.26, railY), const Offset(-0.26, 0), stroke(soft, 0.02));
      canvas.drawLine(
        s.hip + const Offset(-0.07, 0.04),
        s.hip + const Offset(0.07, 0.04),
        stroke(c, 0.04),
      );
      const fly = Offset(0.74, -0.14);
      canvas.drawLine(const Offset(0.62, 0), fly, stroke(soft, 0.03));
      canvas.drawCircle(fly, 0.1, Paint()..color = soft.withValues(alpha: 0.5));
      canvas.drawLine(s.handN, fly, stroke(c.withValues(alpha: 0.7), 0.008));
      canvas.drawLine(
        s.footN + const Offset(0.03, -0.06),
        s.footN + const Offset(0.05, 0.01),
        stroke(c, 0.03),
      );
    }
  }

  void _paintBarbell(Canvas canvas, _Skeleton s, Color c, Paint Function(Color, double) stroke) {
    if (!motion.props.contains(DemoProp.barbell)) return;
    if (motion.view == DemoView.front) {
      canvas.drawLine(
        s.handF - const Offset(0.2, 0),
        s.handN + const Offset(0.2, 0),
        stroke(c, 0.02),
      );
      return;
    }
    canvas.drawCircle(s.handN, 0.098, Paint()..color = c.withValues(alpha: 0.92));
    canvas.drawCircle(s.handN, 0.098, stroke(c, 0.012));
    canvas.drawCircle(s.handN, 0.06, stroke(c.withValues(alpha: 0.5), 0.006));
    canvas.drawCircle(s.handN, 0.018, Paint()..color = c.withValues(alpha: 0.35));
  }

  void _paintPropsFront(
    Canvas canvas,
    _Skeleton s,
    double phase,
    Color c,
    Paint Function(Color, double) stroke,
  ) {
    final props = motion.props;

    if (motion.band case final band?) {
      void line(Offset a, Offset b) {
        // Thins as it stretches, like the real thing.
        final w = (0.02 - (b - a).distance * 0.009).clamp(0.009, 0.02);
        canvas.drawLine(a, b, stroke(accent, w));
      }

      switch (band) {
        case BandStyle.underFeet:
          line(s.footN + const Offset(0.02, 0.02), s.handN);
          if (motion.view == DemoView.front) line(s.footF + const Offset(-0.02, 0.02), s.handF);
        case BandStyle.betweenHands:
          line(s.handF, s.handN);
        case BandStyle.anchored:
          final a = motion.bandAnchor!;
          line(a, s.handN);
          canvas.drawCircle(a, 0.03, Paint()..color = c);
      }
    }

    if (motion.cableAnchor != null) {
      final a = motion.cableAnchor!;
      final line = stroke(c.withValues(alpha: 0.8), 0.008);
      if (motion.view == DemoView.front) {
        canvas.drawLine(a, s.handN, line);
        canvas.drawLine(Offset(-a.dx, a.dy), s.handF, line);
      } else {
        canvas.drawLine(a, s.handN, line);
      }
    }

    if (props.contains(DemoProp.legPress)) {
      const plate = Offset(0.707, 0.707);
      final mid = s.toeN + const Offset(0.025, -0.01);
      canvas.drawLine(mid - plate * 0.12, mid + plate * 0.12, stroke(c, 0.035));
    }

    if (props.contains(DemoProp.rope)) {
      // Side view of a turning rope: its loop as a faint ellipse round the
      // body, and the rope itself as a bright arc sweeping that loop.
      final oval = Rect.fromCenter(center: s.hip, width: 0.48, height: 1.12);
      canvas.drawOval(oval, stroke(accent.withValues(alpha: 0.14), 0.008));
      final a = phase * 2 * math.pi + math.pi / 2;
      canvas.drawArc(oval, a - 0.55, 1.1, false, stroke(accent, 0.014));
      // Handle-to-loop link so the rope visibly comes from the hands.
      final p = s.hip + Offset(0.24 * math.cos(a), 0.56 * math.sin(a));
      canvas.drawLine(
        s.handN,
        Offset.lerp(s.handN, p, 0.25)!,
        stroke(accent.withValues(alpha: 0.6), 0.01),
      );
    }
  }

  @override
  bool shouldRepaint(covariant ExerciseDemoPainter old) =>
      old.motion != motion || old.progress != progress || old.accent != accent || old.dark != dark;
}

/// Plays an exercise demo. With [playing] false it shows a still frame, which
/// is what long lists use so dozens of rows don't all animate at once.
class ExerciseDemo extends StatefulWidget {
  const ExerciseDemo({
    super.key,
    required this.demoId,
    this.primary = const [],
    this.secondary = const [],
    this.playing = true,
    this.speed = 1.0,
    this.accent,
    this.stillPhase = 0.55,
    this.drive,
  });

  final String demoId;
  final List<Muscle> primary;
  final List<Muscle> secondary;
  final bool playing;
  final double speed;
  final Color? accent;

  /// Frame shown when not playing (0..1 through the loop).
  final double stillPhase;

  /// Takes over the clock (0..1 through the loop), so the follow-along player
  /// can keep the figure in time with its rep counter.
  final ValueListenable<double>? drive;

  @override
  State<ExerciseDemo> createState() => _ExerciseDemoState();
}

class _ExerciseDemoState extends State<ExerciseDemo> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this);

  DemoMotion? get _motion => ExerciseDemos.byId(widget.demoId);

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(ExerciseDemo old) {
    super.didUpdateWidget(old);
    if (old.demoId != widget.demoId || old.playing != widget.playing || old.speed != widget.speed) {
      _sync();
    }
  }

  void _sync() {
    final m = _motion;
    if (m == null) return;
    final ms = (m.period.inMilliseconds / widget.speed).round();
    _c.duration = Duration(milliseconds: ms);
    final reduce =
        WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.disableAnimations;
    if (widget.drive == null && widget.playing && !reduce) {
      _c.repeat();
    } else {
      _c.stop();
      _c.value = widget.stillPhase;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = _motion;
    if (m == null) return const SizedBox.shrink();
    return RepaintBoundary(
      child: CustomPaint(
        painter: ExerciseDemoPainter(
          motion: m,
          progress: widget.drive ?? _c,
          accent: widget.accent ?? AppColors.limeInk,
          dark: Theme.of(context).brightness == Brightness.dark,
          primary: widget.primary,
          secondary: widget.secondary,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}
