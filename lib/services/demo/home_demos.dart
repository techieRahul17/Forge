import 'dart:math' as math;
import 'dart:ui';

import 'exercise_demo.dart';

// =============================================================================
// Demos for the no-equipment home pack.
//
// Same conventions as exercise_demo.dart. Moves where hands or feet must stay
// planted (push-up variants, dips, rows, split squats, quadruped work) are
// built with [solvePose]: give where the hip, hands and feet are, and the
// joint angles are solved, so nothing slides or floats between keyframes.
// Coordinates are body units with the ground at y = 0 and up negative.
// =============================================================================

const _pi = math.pi;

// Hands on hips — shared by lunges, calf raises and split squats.
const _hipsArm = -0.5;
const _hipsForearm = 0.9;

/// All-fours base (bird dog, donkey kicks): knees under hips, hands under
/// shoulders.
DemoPose _quad({double? arm, double? forearm, double? thigh, double? shin}) => solvePose(
  hip: const Offset(0, -0.26),
  torso: 1.3,
  hand: arm == null ? const Offset(0.285, -0.025) : null,
  arm: arm ?? 0,
  forearm: forearm ?? 0,
  thigh: thigh ?? 0,
  shin: shin ?? -_pi / 2,
  footAngle: 2.9,
);

final Map<String, DemoMotion> homeDemos = {
  // ===================================================================== legs
  'air_squat': const DemoMotion(
    frames: [
      DemoPose(torso: 0.05, arm: 0.1, forearm: 0.1),
      DemoPose(torso: 0.6, thigh: 1.45, shin: -0.55, arm: 1.5, forearm: 1.55),
    ],
  ),
  'pistol_squat': const DemoMotion(
    period: Duration(milliseconds: 3400),
    frames: [
      DemoPose(torso: 0.08, arm: 1.45, forearm: 1.5, thighB: 1.15, shinB: 1.15, footB: 2.7),
      DemoPose(
        torso: 0.8,
        thigh: 1.75,
        shin: -0.75,
        arm: 1.45,
        forearm: 1.5,
        thighB: 1.5,
        shinB: 1.5,
        footB: 3.0,
      ),
    ],
  ),
  'jump_squat': const DemoMotion(
    playback: DemoPlayback.sequence,
    period: Duration(milliseconds: 2600),
    frames: [
      DemoPose(torso: 0.05, arm: -0.3, forearm: -0.2),
      DemoPose(torso: 0.65, thigh: 1.45, shin: -0.55, arm: -0.6, forearm: -0.5, foot: 1.6),
      DemoPose(torso: 0.0, arm: 2.7, forearm: 2.8, thigh: 0.05, shin: -0.1, foot: 2.4, lift: 0.14),
      DemoPose(torso: 0.6, thigh: 1.35, shin: -0.5, arm: 1.2, forearm: 1.3, foot: 1.6),
    ],
  ),
  'lunge_bw': const DemoMotion(
    frames: [
      DemoPose(
        torso: 0.04,
        arm: _hipsArm,
        forearm: _hipsForearm,
        thigh: 0.38,
        shin: -0.02,
        thighB: -0.38,
        shinB: -0.38,
        footB: 2.4,
      ),
      DemoPose(
        torso: 0.06,
        arm: _hipsArm,
        forearm: _hipsForearm,
        thigh: 1.45,
        shin: -0.05,
        thighB: -0.2,
        shinB: -1.4,
        footB: 2.7,
      ),
    ],
  ),
  'bulgarian_split_squat': DemoMotion(
    anchor: DemoAnchor.fixed,
    platform: const Rect.fromLTRB(-0.62, -0.26, -0.34, 0),
    frames: [
      solvePose(
        hip: const Offset(0, -0.47),
        torso: 0.1,
        foot: const Offset(0.12, -0.03),
        footB: const Offset(-0.42, -0.29),
        footAngleB: -1.75,
        arm: _hipsArm,
        forearm: _hipsForearm,
      ),
      solvePose(
        hip: const Offset(-0.05, -0.27),
        torso: 0.3,
        foot: const Offset(0.12, -0.03),
        footB: const Offset(-0.42, -0.29),
        footAngleB: -1.75,
        arm: _hipsArm,
        forearm: _hipsForearm,
      ),
    ],
  ),
  'glute_bridge': const DemoMotion(
    period: Duration(milliseconds: 2600),
    props: {DemoProp.mat},
    frames: [
      DemoPose(torso: -_pi / 2, thigh: 2.6, shin: 0.5, arm: 1.6, forearm: 1.6),
      DemoPose(torso: -2.02, thigh: 2.2, shin: 0.25, arm: 1.62, forearm: 1.62),
    ],
  ),
  'single_leg_bridge': const DemoMotion(
    period: Duration(milliseconds: 2600),
    props: {DemoProp.mat},
    frames: [
      DemoPose(
        torso: -_pi / 2,
        thigh: 2.6,
        shin: 0.5,
        thighB: 2.35,
        shinB: 2.35,
        arm: 1.6,
        forearm: 1.6,
      ),
      DemoPose(
        torso: -2.02,
        thigh: 2.2,
        shin: 0.25,
        thighB: 2.0,
        shinB: 2.0,
        arm: 1.62,
        forearm: 1.62,
      ),
    ],
  ),
  'wall_sit': const DemoMotion(
    anchor: DemoAnchor.fixed,
    period: Duration(milliseconds: 4000),
    platform: Rect.fromLTRB(-0.16, -0.95, -0.065, 0),
    platformStyle: PlatformStyle.wall,
    frames: [
      DemoPose(hipY: -0.26, torso: 0, thigh: _pi / 2, shin: 0, arm: 0.15, forearm: 0.15),
      DemoPose(hipY: -0.26, torso: 0.02, thigh: _pi / 2, shin: 0, arm: 0.2, forearm: 0.22),
    ],
  ),
  'calf_raise_bw': const DemoMotion(
    period: Duration(milliseconds: 2200),
    frames: [
      DemoPose(arm: _hipsArm, forearm: _hipsForearm, foot: _pi / 2 - 0.15),
      DemoPose(arm: _hipsArm, forearm: _hipsForearm, foot: 2.35),
    ],
  ),
  'step_up': DemoMotion(
    anchor: DemoAnchor.fixed,
    platform: const Rect.fromLTRB(0.04, -0.14, 0.4, 0),
    frames: [
      solvePose(
        hip: const Offset(0, -0.45),
        torso: 0.3,
        foot: const Offset(0.2, -0.17),
        footB: const Offset(-0.12, -0.03),
        footAngleB: 1.9,
        arm: 0.45,
        forearm: 0.7,
        armB: -0.4,
        forearmB: -0.1,
      ),
      solvePose(
        hip: const Offset(0.19, -0.62),
        torso: 0.05,
        foot: const Offset(0.2, -0.17),
        thighB: 1.15,
        shinB: -0.05,
        arm: -0.3,
        forearm: 0.1,
        armB: 0.4,
        forearmB: 1.0,
      ),
    ],
  ),
  'donkey_kick': DemoMotion(
    anchor: DemoAnchor.fixed,
    period: Duration(milliseconds: 2200),
    props: const {DemoProp.mat},
    frames: [_quad(), _quad(thigh: -1.75, shin: -3.05)],
  ),
  'good_morning': const DemoMotion(
    period: Duration(milliseconds: 3000),
    frames: [
      DemoPose(torso: 0.03, thigh: 0.05, shin: -0.03, arm: -2.5, forearm: 1.9),
      DemoPose(torso: 1.35, thigh: 0.3, shin: -0.12, arm: -3.82, forearm: 0.58),
    ],
  ),

  // ===================================================================== push
  'knee_pushup': DemoMotion(
    anchor: DemoAnchor.fixed,
    props: const {DemoProp.mat},
    frames: [
      solvePose(
        hip: const Offset(0.043, -0.154),
        torso: 1.1,
        hand: const Offset(0.3, -0.025),
        thigh: -1.0,
        shin: -2.4,
      ),
      solvePose(
        hip: const Offset(0.072, -0.091),
        torso: 1.42,
        hand: const Offset(0.3, -0.025),
        thigh: -1.3,
        shin: -2.4,
      ),
    ],
  ),
  'pike_pushup': DemoMotion(
    anchor: DemoAnchor.fixed,
    props: const {DemoProp.mat},
    frames: [
      solvePose(
        hip: const Offset(-0.02, -0.4),
        torso: 2.25,
        hand: const Offset(0.32, -0.025),
        foot: const Offset(-0.22, -0.04),
        footAngle: 2.3,
      ),
      solvePose(
        hip: const Offset(0.0, -0.34),
        torso: 2.5,
        hand: const Offset(0.32, -0.025),
        foot: const Offset(-0.22, -0.04),
        footAngle: 2.3,
      ),
    ],
  ),
  'decline_pushup': DemoMotion(
    anchor: DemoAnchor.fixed,
    platform: const Rect.fromLTRB(-0.62, -0.27, -0.36, 0),
    frames: [
      solvePose(
        hip: const Offset(-0.04, -0.38),
        torso: 1.75,
        hand: const Offset(0.3, -0.025),
        foot: const Offset(-0.45, -0.3),
        footAngle: 2.6,
      ),
      solvePose(
        hip: const Offset(-0.02, -0.3),
        torso: 1.9,
        hand: const Offset(0.3, -0.025),
        foot: const Offset(-0.45, -0.3),
        footAngle: 2.6,
      ),
    ],
  ),
  'chair_dip': DemoMotion(
    anchor: DemoAnchor.fixed,
    platform: const Rect.fromLTRB(-0.38, -0.36, -0.07, 0),
    platformStyle: PlatformStyle.chair,
    frames: [
      solvePose(
        hip: const Offset(-0.04, -0.34),
        torso: 0.05,
        hand: const Offset(-0.1, -0.385),
        foot: const Offset(0.3, -0.04),
      ),
      solvePose(
        hip: const Offset(-0.02, -0.2),
        torso: 0.12,
        hand: const Offset(-0.1, -0.385),
        foot: const Offset(0.3, -0.04),
      ),
    ],
  ),
  'arm_circles': const DemoMotion(
    view: DemoView.front,
    playback: DemoPlayback.cycle,
    alternate: false,
    period: Duration(milliseconds: 1100),
    frames: [
      DemoPose(arm: 1.42, forearm: 1.46),
      DemoPose(arm: 1.57, forearm: 1.68),
      DemoPose(arm: 1.72, forearm: 1.76),
      DemoPose(arm: 1.57, forearm: 1.52),
    ],
  ),

  // ===================================================================== pull
  'table_row': DemoMotion(
    anchor: DemoAnchor.fixed,
    platform: const Rect.fromLTRB(0.08, -0.655, 0.78, 0),
    platformStyle: PlatformStyle.table,
    frames: [
      solvePose(
        hip: const Offset(-0.021, -0.196),
        torso: 1.2,
        hand: const Offset(0.27, -0.62),
        foot: const Offset(-0.45, -0.035),
        footAngle: 2.8,
      ),
      solvePose(
        hip: const Offset(-0.076, -0.297),
        torso: 0.95,
        hand: const Offset(0.27, -0.62),
        foot: const Offset(-0.45, -0.035),
        footAngle: 2.8,
        elbow: 1,
      ),
    ],
  ),
  'superman': const DemoMotion(
    period: Duration(milliseconds: 2600),
    props: {DemoProp.mat},
    frames: [
      DemoPose(torso: _pi / 2, arm: 1.6, forearm: 1.6, thigh: -_pi / 2, shin: -_pi / 2, foot: 3.0),
      DemoPose(torso: 1.38, arm: 1.88, forearm: 1.88, thigh: -1.78, shin: -1.82, foot: 3.1),
    ],
  ),
  'reverse_snow_angel': const DemoMotion(
    period: Duration(milliseconds: 3000),
    props: {DemoProp.mat},
    frames: [
      DemoPose(torso: 1.48, arm: -1.45, forearm: -1.45, thigh: -_pi / 2, shin: -_pi / 2, foot: 3.0),
      DemoPose(torso: 1.48, arm: -4.78, forearm: -4.78, thigh: -_pi / 2, shin: -_pi / 2, foot: 3.0),
    ],
  ),

  // ===================================================================== core
  'crunch': const DemoMotion(
    period: Duration(milliseconds: 2200),
    props: {DemoProp.mat},
    frames: [
      DemoPose(torso: -_pi / 2, thigh: 2.5, shin: 0.55, arm: 2.6, forearm: 1.2),
      DemoPose(torso: -1.0, thigh: 2.5, shin: 0.55, arm: 2.03, forearm: 0.63),
    ],
  ),
  'bicycle_crunch': const DemoMotion(
    playback: DemoPlayback.cycle,
    period: Duration(milliseconds: 1500),
    props: {DemoProp.mat},
    frames: [
      DemoPose(torso: -1.1, arm: 2.6, forearm: -1.08, thigh: 2.3, shin: 1.0),
      DemoPose(torso: -1.1, arm: 2.6, forearm: -1.08, thigh: 1.75, shin: 1.65),
    ],
  ),
  'leg_raise': const DemoMotion(
    props: {DemoProp.mat},
    frames: [
      DemoPose(torso: -_pi / 2, arm: 1.62, forearm: 1.62, thigh: 1.5, shin: 1.5, foot: 2.6),
      DemoPose(torso: -_pi / 2, arm: 1.62, forearm: 1.62, thigh: 3.0, shin: 3.0, foot: 4.3),
    ],
  ),
  'flutter_kicks': const DemoMotion(
    playback: DemoPlayback.cycle,
    period: Duration(milliseconds: 800),
    props: {DemoProp.mat},
    frames: [
      DemoPose(torso: -1.45, arm: 1.62, forearm: 1.62, thigh: 1.85, shin: 1.85, foot: 3.0),
      DemoPose(torso: -1.45, arm: 1.62, forearm: 1.62, thigh: 1.5, shin: 1.5, foot: 2.8),
    ],
  ),
  'mountain_climber': DemoMotion(
    anchor: DemoAnchor.fixed,
    playback: DemoPlayback.cycle,
    period: const Duration(milliseconds: 750),
    props: const {DemoProp.mat},
    frames: [
      solvePose(
        hip: const Offset(0, -0.27),
        torso: 1.4,
        hand: const Offset(0.28, -0.025),
        foot: const Offset(-0.38, -0.035),
        footAngle: 2.5,
      ),
      solvePose(
        hip: const Offset(0, -0.28),
        torso: 1.38,
        hand: const Offset(0.28, -0.025),
        foot: const Offset(0.1, -0.09),
        footAngle: 2.0,
      ),
    ],
  ),
  'side_plank': const DemoMotion(
    view: DemoView.front,
    period: Duration(milliseconds: 4000),
    props: {DemoProp.mat},
    frames: [
      DemoPose(
        torso: 1.15,
        arm: 0,
        forearm: 0,
        armB: -_pi,
        forearmB: -_pi,
        thigh: -1.15,
        shin: -1.15,
        thighB: 1.15,
        shinB: 1.15,
      ),
      DemoPose(
        torso: 1.1,
        arm: 0.02,
        forearm: 0.02,
        armB: -_pi + 0.05,
        forearmB: -_pi + 0.05,
        thigh: -1.1,
        shin: -1.1,
        thighB: 1.1,
        shinB: 1.1,
      ),
    ],
  ),
  'dead_bug': const DemoMotion(
    playback: DemoPlayback.cycle,
    period: Duration(milliseconds: 3200),
    props: {DemoProp.mat},
    frames: [
      // near leg reaches out while the near arm stays up…
      DemoPose(torso: -_pi / 2, arm: _pi, forearm: _pi, thigh: 1.85, shin: 1.75, foot: 2.6),
      DemoPose(torso: -_pi / 2, arm: _pi, forearm: _pi, thigh: _pi, shin: _pi / 2, foot: _pi),
      // …then the near arm reaches overhead while the leg stays bent.
      DemoPose(torso: -_pi / 2, arm: 4.1, forearm: 4.1, thigh: _pi, shin: _pi / 2, foot: _pi),
      DemoPose(torso: -_pi / 2, arm: _pi, forearm: _pi, thigh: _pi, shin: _pi / 2, foot: _pi),
    ],
  ),
  'bird_dog': DemoMotion(
    anchor: DemoAnchor.fixed,
    playback: DemoPlayback.cycle,
    period: const Duration(milliseconds: 3600),
    props: const {DemoProp.mat},
    frames: [_quad(thigh: -1.62, shin: -1.62), _quad(), _quad(arm: 1.62, forearm: 1.62), _quad()],
  ),
  'hollow_hold': const DemoMotion(
    period: Duration(milliseconds: 4000),
    props: {DemoProp.mat},
    frames: [
      DemoPose(torso: -1.2, arm: -1.9, forearm: -1.9, thigh: 1.85, shin: 1.85, foot: 2.8),
      DemoPose(torso: -1.25, arm: -1.85, forearm: -1.85, thigh: 1.8, shin: 1.8, foot: 2.8),
    ],
  ),
  'v_up': const DemoMotion(
    period: Duration(milliseconds: 2400),
    props: {DemoProp.mat},
    frames: [
      DemoPose(torso: -_pi / 2, arm: -1.6, forearm: -1.6, thigh: 1.57, shin: 1.57, foot: 2.6),
      DemoPose(torso: -0.55, arm: 2.3, forearm: 2.4, thigh: 2.55, shin: 2.55, foot: 3.6),
    ],
  ),

  // =================================================================== cardio
  'jumping_jacks': const DemoMotion(
    view: DemoView.front,
    playback: DemoPlayback.cycle,
    alternate: false,
    period: Duration(milliseconds: 1000),
    frames: [
      DemoPose(arm: 0.12, forearm: 0.1, thigh: 0.04, shin: 0.02),
      DemoPose(arm: 1.5, forearm: 1.6, thigh: 0.2, shin: 0.18, lift: 0.06),
      DemoPose(arm: 2.85, forearm: 2.95, thigh: 0.32, shin: 0.3),
      DemoPose(arm: 1.5, forearm: 1.6, thigh: 0.2, shin: 0.18, lift: 0.06),
    ],
  ),
  'high_knees': const DemoMotion(
    playback: DemoPlayback.cycle,
    period: Duration(milliseconds: 700),
    frames: [
      DemoPose(torso: 0.05, thigh: 1.6, shin: -0.1, arm: -0.6, forearm: 0.9, foot: 2.0),
      DemoPose(torso: 0.05, thigh: 0.6, shin: -0.2, arm: -0.1, forearm: 1.4, foot: 1.9),
      DemoPose(torso: 0.05, thigh: 0.0, shin: -0.15, arm: 0.45, forearm: 1.9, foot: 2.3),
      DemoPose(torso: 0.05, thigh: 0.15, shin: -0.4, arm: 0.1, forearm: 1.5, foot: 2.2),
    ],
  ),
  'butt_kicks': const DemoMotion(
    playback: DemoPlayback.cycle,
    period: Duration(milliseconds: 700),
    frames: [
      DemoPose(torso: 0.12, thigh: -0.15, shin: -2.6, arm: -0.5, forearm: 0.9, foot: 3.4),
      DemoPose(torso: 0.12, thigh: -0.05, shin: -1.2, arm: -0.1, forearm: 1.3, foot: 2.6),
      DemoPose(torso: 0.12, thigh: 0.0, shin: 0.0, arm: 0.45, forearm: 1.8, foot: 2.2),
      DemoPose(torso: 0.12, thigh: 0.0, shin: -0.6, arm: 0.1, forearm: 1.4, foot: 2.4),
    ],
  ),
  'tuck_jump': const DemoMotion(
    playback: DemoPlayback.sequence,
    period: Duration(milliseconds: 2400),
    frames: [
      DemoPose(torso: 0.05, arm: -0.2, forearm: -0.1),
      DemoPose(torso: 0.5, thigh: 1.2, shin: -0.5, arm: -0.6, forearm: -0.5, foot: 1.6),
      DemoPose(torso: 0.15, thigh: 1.9, shin: -0.4, arm: 1.2, forearm: 1.6, foot: 1.8, lift: 0.22),
      DemoPose(torso: 0.45, thigh: 1.1, shin: -0.45, arm: 0.6, forearm: 0.9, foot: 1.6),
    ],
  ),
  'inchworm': DemoMotion(
    anchor: DemoAnchor.fixed,
    period: const Duration(milliseconds: 4800),
    props: const {DemoProp.mat},
    frames: [
      const DemoPose(hipX: -0.1, hipY: -0.49, foot: _pi / 2),
      solvePose(
        hip: const Offset(-0.08, -0.48),
        torso: 2.3,
        hand: const Offset(0.14, -0.025),
        foot: const Offset(-0.1, -0.03),
      ),
      solvePose(
        hip: const Offset(-0.05, -0.4),
        torso: 2.0,
        hand: const Offset(0.32, -0.025),
        foot: const Offset(-0.1, -0.035),
        footAngle: 2.0,
      ),
      solvePose(
        hip: const Offset(0.3, -0.25),
        torso: 1.35,
        hand: const Offset(0.58, -0.025),
        foot: const Offset(-0.1, -0.035),
        footAngle: 2.5,
      ),
    ],
  ),
};
