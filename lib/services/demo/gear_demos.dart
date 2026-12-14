import 'dart:math' as math;
import 'dart:ui';

import 'exercise_demo.dart';

// =============================================================================
// Demos for the dumbbell, kettlebell, band and pull-up bar basics.
//
// The same body positions are used with different gear, so the poses are shared
// and each demo only picks its prop or band.
// =============================================================================

const _pi = math.pi;

const _row = [
  DemoPose(torso: 1.15, thigh: 0.4, shin: -0.25),
  DemoPose(torso: 1.15, thigh: 0.4, shin: -0.25, arm: -1.05, forearm: 0.15),
];

const _hinge = [
  DemoPose(torso: 0.03, thigh: 0.05, shin: -0.03),
  DemoPose(torso: 1.25, thigh: 0.3, shin: -0.12, arm: 0.02, forearm: 0.02),
];

const _press = [
  DemoPose(arm: 0.25, forearm: _pi - 0.15),
  DemoPose(arm: _pi - 0.08, forearm: _pi - 0.05),
];

/// Weight held at the chest.
const _goblet = [
  DemoPose(torso: 0.06, arm: 0.3, forearm: 2.8),
  DemoPose(torso: 0.6, thigh: 1.45, shin: -0.55, arm: 0.35, forearm: 2.5),
];

/// On the floor, knees bent; the elbows stop at the ground.
const _floorPress = [
  DemoPose(torso: -_pi / 2, thigh: 2.6, shin: 0.5, arm: _pi, forearm: _pi),
  DemoPose(torso: -_pi / 2, thigh: 2.6, shin: 0.5, arm: 1.5, forearm: _pi),
];

const _curl = [DemoPose(arm: 0.05, forearm: 0.1), DemoPose(arm: 0.15, forearm: 2.65)];

const Map<String, DemoMotion> gearDemos = {
  // ================================================================ dumbbells
  'db_floor_press': DemoMotion(props: {DemoProp.dumbbell, DemoProp.mat}, frames: _floorPress),
  'db_row': DemoMotion(props: {DemoProp.dumbbell}, frames: _row),
  'db_goblet_squat': DemoMotion(props: {DemoProp.dumbbell}, frames: _goblet),
  'db_rdl': DemoMotion(
    period: Duration(milliseconds: 3200),
    props: {DemoProp.dumbbell},
    frames: _hinge,
  ),
  'db_press': DemoMotion(props: {DemoProp.dumbbell}, frames: _press),
  'db_overhead_extension': DemoMotion(
    props: {DemoProp.dumbbell},
    frames: [
      DemoPose(arm: _pi + 0.05, forearm: _pi),
      DemoPose(arm: _pi + 0.05, forearm: 5.3),
    ],
  ),

  // =============================================================== kettlebell
  'kb_goblet_squat': DemoMotion(props: {DemoProp.kettlebell}, frames: _goblet),
  'kb_deadlift': DemoMotion(
    period: Duration(milliseconds: 3000),
    props: {DemoProp.kettlebell},
    frames: [
      DemoPose(torso: 0.03),
      DemoPose(torso: 1.0, thigh: 1.0, shin: -0.25, arm: 0.04, forearm: 0.04),
    ],
  ),
  'kb_row': DemoMotion(
    props: {DemoProp.kettlebell},
    frames: [
      DemoPose(torso: 1.15, thigh: 0.4, shin: -0.25, armB: 0.5, forearmB: 0.2),
      DemoPose(
        torso: 1.15,
        thigh: 0.4,
        shin: -0.25,
        arm: -1.05,
        forearm: 0.15,
        armB: 0.5,
        forearmB: 0.2,
      ),
    ],
  ),
  'kb_press': DemoMotion(
    props: {DemoProp.kettlebell},
    frames: [
      DemoPose(arm: 0.25, forearm: _pi - 0.15, armB: -0.1, forearmB: 0.1),
      DemoPose(arm: _pi - 0.08, forearm: _pi - 0.05, armB: -0.1, forearmB: 0.1),
    ],
  ),
  'kb_floor_press': DemoMotion(
    props: {DemoProp.kettlebell, DemoProp.mat},
    frames: [
      DemoPose(
        torso: -_pi / 2,
        thigh: 2.6,
        shin: 0.5,
        arm: _pi,
        forearm: _pi,
        armB: 1.6,
        forearmB: 1.6,
      ),
      DemoPose(
        torso: -_pi / 2,
        thigh: 2.6,
        shin: 0.5,
        arm: 1.5,
        forearm: _pi,
        armB: 1.6,
        forearmB: 1.6,
      ),
    ],
  ),

  // ===================================================================== band
  'band_row': DemoMotion(band: BandStyle.underFeet, frames: _row),
  'band_rdl': DemoMotion(
    period: Duration(milliseconds: 3200),
    band: BandStyle.underFeet,
    frames: _hinge,
  ),
  'band_squat': DemoMotion(band: BandStyle.underFeet, frames: _goblet),
  'band_press': DemoMotion(band: BandStyle.underFeet, frames: _press),
  'band_curl': DemoMotion(
    period: Duration(milliseconds: 2400),
    band: BandStyle.underFeet,
    frames: _curl,
  ),
  'band_lateral_raise': DemoMotion(
    view: DemoView.front,
    band: BandStyle.underFeet,
    frames: [DemoPose(arm: 0.12, forearm: 0.15), DemoPose(arm: 1.5, forearm: 1.6)],
  ),
  'band_pull_apart': DemoMotion(
    view: DemoView.front,
    band: BandStyle.betweenHands,
    frames: [
      DemoPose(arm: 1.0, forearm: -1.3, thigh: 0.08, shin: 0.02),
      DemoPose(arm: 1.55, forearm: 1.57, thigh: 0.08, shin: 0.02),
    ],
  ),
  'band_chest_press': DemoMotion(
    band: BandStyle.anchored,
    bandAnchor: Offset(-0.55, -0.72),
    frames: [
      DemoPose(
        torso: 0.1,
        thigh: 0.25,
        shin: 0.0,
        thighB: -0.25,
        shinB: -0.4,
        arm: -0.9,
        forearm: 1.5,
      ),
      DemoPose(
        torso: 0.1,
        thigh: 0.25,
        shin: 0.0,
        thighB: -0.25,
        shinB: -0.4,
        arm: 1.5,
        forearm: 1.55,
      ),
    ],
  ),
  'band_pulldown': DemoMotion(
    band: BandStyle.anchored,
    bandAnchor: Offset(0.42, -1.2),
    props: {DemoProp.mat},
    frames: [
      DemoPose(torso: 0.1, arm: 2.55, forearm: 2.6, thigh: 0, shin: -_pi / 2, foot: _pi),
      DemoPose(torso: -0.05, arm: -0.1, forearm: 2.3, thigh: 0, shin: -_pi / 2, foot: _pi),
    ],
  ),
  'band_pushdown': DemoMotion(
    period: Duration(milliseconds: 2400),
    band: BandStyle.anchored,
    bandAnchor: Offset(0.25, -1.1),
    frames: [
      DemoPose(torso: 0.15, arm: 0.12, forearm: 2.2),
      DemoPose(torso: 0.15, arm: 0.12, forearm: 0.12),
    ],
  ),
  'band_face_pull': DemoMotion(
    band: BandStyle.anchored,
    bandAnchor: Offset(0.7, -0.78),
    frames: [
      DemoPose(torso: -0.05, arm: 1.6, forearm: 1.62),
      DemoPose(torso: -0.08, arm: -1.6, forearm: 2.35),
    ],
  ),

  // ============================================================== pull-up bar
  'hanging_knee_raise': DemoMotion(
    anchor: DemoAnchor.hands,
    props: {DemoProp.pullupBar},
    frames: [
      DemoPose(arm: _pi - 0.05, forearm: _pi - 0.03, thigh: 0.05, shin: 0.02),
      DemoPose(torso: -0.12, arm: _pi - 0.18, forearm: _pi - 0.13, thigh: 1.9, shin: 0.1),
    ],
  ),
  'dead_hang': DemoMotion(
    anchor: DemoAnchor.hands,
    period: Duration(milliseconds: 4000),
    props: {DemoProp.pullupBar},
    frames: [
      DemoPose(torso: 0.02, arm: _pi - 0.03, forearm: _pi - 0.02, thigh: 0.05, shin: -0.1),
      DemoPose(torso: -0.03, arm: _pi - 0.06, forearm: _pi - 0.04, thigh: -0.02, shin: -0.18),
    ],
  ),
};
