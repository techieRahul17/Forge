import 'dart:math' as math;

import '../../data/models/body_shape.dart';
import '../../data/models/exercise.dart';
import '../../data/models/exercise_guide.dart';
import '../../data/models/home_workout.dart';
import '../../data/seed/exercise_guide_seed.dart';
import '../../data/seed/exercise_seed.dart';

/// What a move asks of the body, so a session can be balanced by movement and
/// not only by muscle name.
enum MovePattern { squat, hinge, push, pull, arms, core, cardio, mobility }

/// What the builder has to work with.
class BuildRequest {
  const BuildRequest({
    this.minutes = 20,
    this.focus = WorkoutFocus.fullBody,
    this.level = Difficulty.intermediate,
    this.quiet = false,
    this.smallSpace = false,
    this.gear = const {},
  });

  final int minutes;
  final WorkoutFocus focus;
  final Difficulty level;

  /// No jumping, for flats and late nights.
  final bool quiet;

  /// Everything happens on a yoga mat.
  final bool smallSpace;
  final Set<Gear> gear;

  static const lengths = [10, 15, 20, 30, 45];

  BuildRequest copyWith({
    int? minutes,
    WorkoutFocus? focus,
    Difficulty? level,
    bool? quiet,
    bool? smallSpace,
    Set<Gear>? gear,
  }) => BuildRequest(
    minutes: minutes ?? this.minutes,
    focus: focus ?? this.focus,
    level: level ?? this.level,
    quiet: quiet ?? this.quiet,
    smallSpace: smallSpace ?? this.smallSpace,
    gear: gear ?? this.gear,
  );

  Map<String, dynamic> toJson() => {
    'minutes': minutes,
    'focus': focus.name,
    'level': level.name,
    'quiet': quiet,
    'small': smallSpace,
  };

  factory BuildRequest.fromJson(Map<dynamic, dynamic> j) => BuildRequest(
    minutes: (j['minutes'] as num?)?.toInt() ?? 20,
    focus: WorkoutFocus.values.asNameMap()[j['focus']] ?? WorkoutFocus.fullBody,
    level: Difficulty.values.asNameMap()[j['level']] ?? Difficulty.intermediate,
    quiet: j['quiet'] as bool? ?? false,
    smallSpace: j['small'] as bool? ?? false,
  );
}

/// Puts together a balanced circuit that fits a time, a room and the gear at
/// hand. The same request and [seed] always give the same session.
abstract final class WorkoutBuilder {
  static const _patterns = <MovePattern, List<String>>{
    MovePattern.squat: [
      'air_squat', 'jump_squat', 'reverse_lunge', 'bulgarian_split_squat', 'wall_sit', //
      'step_up',
      'walking_lunge',
      'db_goblet_squat',
      'kb_goblet_squat',
      'band_squat',
      'calf_raise_bw',
    ],
    MovePattern.hinge: [
      'glute_bridge', 'single_leg_bridge', 'donkey_kick', 'good_morning_bw', 'db_rdl', //
      'kb_deadlift', 'kb_swing', 'band_rdl',
    ],
    MovePattern.push: [
      'pushup', 'knee_pushup', 'wide_pushup', 'decline_pushup', 'pike_pushup', 'db_floor_press', //
      'db_shoulder_press', 'kb_press', 'kb_floor_press', 'band_chest_press', 'band_shoulder_press',
    ],
    MovePattern.pull: [
      'table_row', 'superman', 'reverse_snow_angel', 'db_row', 'kb_row', 'band_row', //
      'band_pulldown', 'band_pull_apart', 'band_face_pull', 'pullup', 'chin_up', 'dead_hang',
    ],
    MovePattern.arms: [
      'diamond_pushup', 'chair_dip', 'arm_circles', 'hammer_curl', 'db_overhead_extension', //
      'lateral_raise', 'band_curl', 'band_pushdown', 'band_lateral_raise',
    ],
    MovePattern.core: [
      'plank',
      'side_plank',
      'crunch',
      'bicycle_crunch',
      'leg_raise',
      'flutter_kicks',
      'dead_bug', //
      'bird_dog', 'hollow_hold', 'v_up', 'hanging_leg_raise', 'hanging_knee_raise',
    ],
    MovePattern.cardio: [
      'jumping_jacks', 'high_knees', 'butt_kicks', 'mountain_climber', 'burpee', 'tuck_jump', //
      'jump_rope', 'inchworm',
    ],
    MovePattern.mobility: [
      'arm_circles', 'inchworm', 'bird_dog', 'dead_bug', 'good_morning_bw', 'glute_bridge', //
      'reverse_snow_angel', 'donkey_kick', 'superman',
    ],
  };

  /// Anything that lands on the floor hard enough for a downstairs neighbour.
  static const loud = {
    'jump_squat', 'jumping_jacks', 'high_knees', 'butt_kicks', 'burpee', 'tuck_jump', //
    'jump_rope',
  };

  /// Needs to travel, swing something, or spread out past the edge of a mat.
  static const roomy = {
    'walking_lunge', 'kb_swing', 'jump_rope', 'burpee', 'inchworm', 'jumping_jacks', //
    'reverse_snow_angel',
  };

  static const _orders = <WorkoutFocus, List<MovePattern>>{
    WorkoutFocus.fullBody: [
      MovePattern.squat,
      MovePattern.push,
      MovePattern.hinge,
      MovePattern.pull,
      MovePattern.core,
      MovePattern.cardio,
      MovePattern.squat,
      MovePattern.arms,
      MovePattern.core,
    ],
    WorkoutFocus.lower: [
      MovePattern.squat,
      MovePattern.hinge,
      MovePattern.squat,
      MovePattern.hinge,
      MovePattern.squat,
      MovePattern.core,
      MovePattern.hinge,
      MovePattern.squat,
      MovePattern.core,
    ],
    WorkoutFocus.upper: [
      MovePattern.push,
      MovePattern.pull,
      MovePattern.arms,
      MovePattern.pull,
      MovePattern.push,
      MovePattern.core,
      MovePattern.arms,
      MovePattern.push,
      MovePattern.pull,
    ],
    WorkoutFocus.core: [MovePattern.core],
    WorkoutFocus.cardio: [
      MovePattern.cardio,
      MovePattern.squat,
      MovePattern.cardio,
      MovePattern.core,
      MovePattern.cardio,
      MovePattern.push,
      MovePattern.cardio,
      MovePattern.squat,
      MovePattern.core,
    ],
    WorkoutFocus.mobility: [MovePattern.mobility],
  };

  /// Work and rest always add up to a minute, so the clock is easy to trust.
  static int workSec(WorkoutFocus focus, Difficulty level) =>
      focus == WorkoutFocus.mobility ? 45 : const [30, 40, 45][level.index];

  static MovePattern patternOf(String id) =>
      _patterns.entries.firstWhere((e) => e.value.contains(id)).key;

  static bool allowed(String id, BuildRequest r) {
    final e = ExerciseSeed.byId(id);
    return e != null &&
        e.canDoWith(r.gear) &&
        !(r.quiet && loud.contains(id)) &&
        !(r.smallSpace && roomy.contains(id));
  }

  static List<String> _pool(MovePattern p, BuildRequest r) {
    final fits = [
      for (final id in _patterns[p]!)
        if (allowed(id, r)) id,
    ];
    final easyEnough = [
      for (final id in fits)
        if (_level(id) <= r.level.index) id,
    ];
    // A harder move than asked for only when there is nothing else at all.
    return easyEnough.isEmpty ? fits : easyEnough;
  }

  static int _level(String id) =>
      (ExerciseGuideSeed.byId(id)?.difficulty ?? Difficulty.beginner).index;

  /// Moves and rounds that land on the time without going over it.
  static (int moves, int rounds) shape(int minutes, {int most = 9}) {
    var best = (math.min(4, most), 2);
    var score = double.infinity;
    for (var n = math.min(4, most); n <= most; n++) {
      for (var r = 2; r <= 6; r++) {
        final spare = minutes - n * r;
        if (spare < 0) continue;
        final s = (r - 3).abs() + (n - 6).abs() * 0.5 + spare * 0.8;
        if (s < score) {
          score = s;
          best = (n, r);
        }
      }
    }
    return best;
  }

  static HomeWorkout build(
    BuildRequest r, {
    int seed = 0,
    MuscleState muscles = const MuscleState(),
  }) {
    final order = _orders[r.focus]!;
    final available = {for (final p in order.toSet()) ..._pool(p, r)}.length;
    final (count, rounds) = shape(r.minutes, most: math.min(9, available));
    final rng = math.Random(seed);
    final picked = <String>[];
    for (var i = 0; i < count; i++) {
      // A pattern can run dry, so the next one in the order stands in for it.
      for (var k = 0; k < order.length; k++) {
        final id = _best(_pool(order[(i + k) % order.length], r), r, picked, rng, muscles);
        if (id == null) continue;
        picked.add(id);
        break;
      }
    }
    return _assemble(r, picked, rounds, seed);
  }

  /// [workout] with the move at [index] traded for another of the same kind,
  /// or null if nothing else fits.
  static HomeWorkout? swap(
    HomeWorkout workout,
    int index,
    BuildRequest r, {
    required int seed,
    MuscleState muscles = const MuscleState(),
  }) {
    final ids = [for (final m in workout.moves) m.id];
    final pattern = r.focus == WorkoutFocus.mobility ? MovePattern.mobility : patternOf(ids[index]);
    final id = _best(_pool(pattern, r), r, ids, math.Random(seed), muscles);
    if (id == null) return null;
    ids[index] = id;
    return _assemble(r, ids, workout.rounds, seed);
  }

  static String? _best(
    List<String> pool,
    BuildRequest r,
    List<String> taken,
    math.Random rng,
    MuscleState muscles,
  ) {
    final used = {for (final id in taken) ...?ExerciseGuideSeed.byId(id)?.primary};
    String? best;
    var top = double.negativeInfinity;
    for (final id in pool) {
      // Drawn even for moves that are skipped, so one swap doesn't reshuffle
      // the luck of everything after it.
      final luck = rng.nextDouble() * 1.2;
      if (taken.contains(id)) continue;
      final primary = ExerciseGuideSeed.byId(id)?.primary ?? const <Muscle>[];
      final tired = primary.fold(0.0, (v, m) => math.max(v, muscles.fresh[m] ?? 0));
      final score =
          luck -
          tired * 1.5 -
          primary.where(used.contains).length * 0.35 -
          (r.level.index - _level(id)).abs() * 0.4 +
          (ExerciseSeed.byId(id)!.gear != null ? 0.5 : 0);
      if (score > top) {
        top = score;
        best = id;
      }
    }
    return best;
  }

  static HomeWorkout _assemble(BuildRequest r, List<String> ids, int rounds, int seed) {
    final work = workSec(r.focus, r.level);
    return HomeWorkout(
      // Unique per session, so starting a new one never resumes an old one.
      id: 'built_${Object.hash(seed, rounds, work, Object.hashAll(ids)).toUnsigned(32)}',
      name: '${r.focus.label} ${r.minutes}',
      blurb: 'Built for ${r.minutes} minutes${_where(r)}.',
      focus: r.focus,
      level: r.level,
      rounds: rounds,
      restSec: 60 - work,
      quiet: !ids.any(loud.contains),
      moves: [for (final id in ids) Move.time(id, work)],
    );
  }

  static String _where(BuildRequest r) => switch ((r.quiet, r.smallSpace)) {
    (true, true) => ', one mat and no noise',
    (true, false) => ' with no jumping',
    (false, true) => ' on one mat',
    _ => '',
  };
}
