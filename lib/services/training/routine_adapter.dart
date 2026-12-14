import 'dart:math' as math;

import '../../data/models/exercise.dart';
import '../../data/models/exercise_guide.dart';
import '../../data/models/workout.dart';
import '../../data/seed/exercise_guide_seed.dart';
import '../../data/seed/exercise_seed.dart';

/// One change made while adapting a routine. [to] is null when nothing the
/// athlete owns trains the same thing, so the move is left out.
class ExerciseSwap {
  const ExerciseSwap({required this.from, required this.to});

  final Exercise from;
  final Exercise? to;
}

class AdaptedRoutine {
  const AdaptedRoutine({required this.exercises, required this.swaps});

  final List<RoutineExercise> exercises;
  final List<ExerciseSwap> swaps;

  bool get changed => swaps.isNotEmpty;
}

/// Rewrites a plan so every move can be done with the gear the athlete owns.
///
/// Swaps stay inside the same movement pattern (a row becomes another row)
/// before falling back to whatever best matches the muscles trained.
abstract final class RoutineAdapter {
  /// Interchangeable moves, best substitute first.
  static const patterns = <List<String>>[
    // Horizontal push
    [
      'bench_press',
      'incline_db_press',
      'db_floor_press',
      'kb_floor_press',
      'band_chest_press',
      'pushup',
      'decline_pushup',
      'wide_pushup',
      'knee_pushup',
    ],
    ['cable_fly', 'band_chest_press', 'wide_pushup', 'decline_pushup', 'pushup'],
    // Vertical push
    ['ohp', 'db_shoulder_press', 'kb_press', 'band_shoulder_press', 'pike_pushup'],
    // Vertical pull
    [
      'lat_pulldown',
      'pullup',
      'chin_up',
      'band_pulldown',
      'db_row',
      'kb_row',
      'table_row',
      'reverse_snow_angel',
    ],
    // Horizontal pull
    ['barbell_row', 'seated_row', 'db_row', 'kb_row', 'band_row', 'table_row', 'superman'],
    // Squat
    [
      'back_squat',
      'leg_press',
      'db_goblet_squat',
      'kb_goblet_squat',
      'band_squat',
      'bulgarian_split_squat',
      'step_up',
      'air_squat',
    ],
    // Hinge
    [
      'deadlift',
      'rdl',
      'db_rdl',
      'kb_deadlift',
      'band_rdl',
      'single_leg_bridge',
      'good_morning_bw',
      'glute_bridge',
    ],
    // Lunge
    ['walking_lunge', 'reverse_lunge', 'bulgarian_split_squat', 'step_up'],
    // Hamstrings
    ['leg_curl', 'db_rdl', 'band_rdl', 'single_leg_bridge', 'glute_bridge', 'good_morning_bw'],
    // Calves
    ['calf_raise', 'calf_raise_bw'],
    // Side delts
    ['lateral_raise', 'band_lateral_raise', 'arm_circles'],
    // Rear delts
    ['face_pull', 'band_face_pull', 'band_pull_apart', 'reverse_snow_angel', 'superman'],
    // Biceps
    ['barbell_curl', 'hammer_curl', 'band_curl', 'chin_up', 'table_row'],
    // Triceps
    [
      'triceps_pushdown',
      'skullcrusher',
      'db_overhead_extension',
      'band_pushdown',
      'chair_dip',
      'diamond_pushup',
    ],
    // Trunk
    ['hanging_leg_raise', 'hanging_knee_raise', 'leg_raise', 'v_up', 'crunch'],
    ['cable_crunch', 'crunch', 'bicycle_crunch', 'leg_raise'],
    // Grip and hang
    ['dead_hang', 'table_row'],
    // Cardio
    [
      'treadmill_run',
      'incline_walk',
      'cycling',
      'rowing',
      'jump_rope',
      'high_knees',
      'jumping_jacks',
      'butt_kicks',
    ],
    // Conditioning
    ['kb_swing', 'jump_squat', 'tuck_jump', 'glute_bridge'],
  ];

  /// Jumping in place for half an hour is nobody's plan, so machine cardio that
  /// turns into home cardio is shortened to this.
  static const maxHomeCardioMin = 10;

  static List<Exercise> missing(Iterable<RoutineExercise> exercises, Set<Gear> owned) => [
    for (final ex in exercises.map((re) => ExerciseSeed.byId(re.exerciseId)).nonNulls)
      if (!ex.canDoWith(owned)) ex,
  ];

  static AdaptedRoutine adapt(List<RoutineExercise> exercises, Set<Gear> owned) {
    // Moves that stay are reserved up front, so a swap early in the list can't
    // duplicate one that comes later.
    final used = {
      for (final re in exercises)
        if (ExerciseSeed.byId(re.exerciseId)?.canDoWith(owned) ?? true) re.exerciseId,
    };
    final out = <RoutineExercise>[];
    final swaps = <ExerciseSwap>[];
    for (final re in exercises) {
      final from = ExerciseSeed.byId(re.exerciseId);
      if (from == null || from.canDoWith(owned)) {
        out.add(re);
        continue;
      }
      final to = substitute(from, owned, exclude: used);
      swaps.add(ExerciseSwap(from: from, to: to));
      if (to == null) continue;
      used.add(to.id);
      out.add(_prescribe(re, from, to));
    }
    return AdaptedRoutine(exercises: out, swaps: swaps);
  }

  /// The closest move to [from] that [owned] allows and [exclude] doesn't rule
  /// out, or null when nothing trains the same muscles.
  static Exercise? substitute(Exercise from, Set<Gear> owned, {Set<String> exclude = const {}}) {
    bool ok(Exercise e) => e.id != from.id && e.canDoWith(owned) && !exclude.contains(e.id);

    final pattern = patterns.where((p) => p.contains(from.id)).firstOrNull ?? const <String>[];
    for (final id in pattern) {
      final e = ExerciseSeed.byId(id);
      if (e != null && ok(e)) return e;
    }

    final target = ExerciseGuideSeed.byId(from.id);
    if (target == null) return null;
    Exercise? best;
    var bestScore = 0;
    for (final e in ExerciseSeed.all) {
      if (!ok(e) || e.isCardio != from.isCardio) continue;
      final g = ExerciseGuideSeed.byId(e.id);
      if (g == null) continue;
      final primary = g.primary.where(target.primary.contains).length;
      final secondary = g.secondary.where(target.primary.contains).length;
      if (primary + secondary == 0) continue;
      final score = primary * 4 + secondary + (e.group == from.group ? 2 : 0);
      if (score > bestScore) {
        best = e;
        bestScore = score;
      }
    }
    return best;
  }

  /// Carries sets and rest over, and makes load and reps sensible for the new
  /// move: 60 kg on a bar is not 60 kg in each hand.
  static RoutineExercise _prescribe(RoutineExercise re, Exercise from, Exercise to) {
    if (to.isCardio) {
      final minutes = re.durationMin == 0 ? maxHomeCardioMin : re.durationMin;
      return RoutineExercise(
        exerciseId: to.id,
        sets: 1,
        reps: 1,
        restSec: re.restSec,
        durationMin: to.gear == Gear.gym ? minutes : math.min(minutes, maxHomeCardioMin),
      );
    }

    final held = ExerciseGuideSeed.byId(to.id)?.mechanic == Mechanic.isometric;
    final loaded = to.equipment == Equipment.dumbbell || to.equipment == Equipment.kettlebell;
    final weight = !loaded
        ? 0.0
        : from.equipment == to.equipment
        ? re.weightKg
        : re.weightKg == 0
        ? 8.0
        : (re.weightKg * 0.3).roundToDouble().clamp(4.0, 24.0);
    final reps = held
        ? 30 // seconds
        : to.gear == Gear.pullupBar
        ? math.min(re.reps, 8)
        : math.max(re.reps, loaded ? 8 : 12);

    return RoutineExercise(
      exerciseId: to.id,
      sets: re.sets,
      reps: reps,
      weightKg: weight,
      restSec: math.min(re.restSec, 90), // lighter loads need less rest
    );
  }
}
