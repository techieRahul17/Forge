import '../models/exercise.dart';
import 'gear_exercise_seed.dart';
import 'home_exercise_seed.dart';

/// Starter movement library. MET values follow the Compendium of Physical
/// Activities (resistance training ~3.5-6.0, vigorous cardio 7-11).
///
/// Extend this list — or replace it with a remote fetch in `ExerciseRepository`
/// — without touching any UI code.
abstract final class ExerciseSeed {
  static const all = <Exercise>[
    // ---- Chest ----
    Exercise(
      id: 'bench_press',
      name: 'Barbell Bench Press',
      group: MuscleGroup.chest,
      equipment: Equipment.barbell,
      met: 5.0,
      cues: ['Shoulder blades pinned', 'Bar to lower chest', 'Drive feet into floor'],
    ),
    Exercise(
      id: 'incline_db_press',
      name: 'Incline Dumbbell Press',
      group: MuscleGroup.chest,
      equipment: Equipment.dumbbell,
      met: 4.5,
      needs: Gear.gym,
      cues: ['30-45 degree bench', 'Elbows at 45 degrees'],
    ),
    Exercise(
      id: 'cable_fly',
      name: 'Cable Fly',
      group: MuscleGroup.chest,
      equipment: Equipment.cable,
      met: 3.8,
    ),
    Exercise(
      id: 'pushup',
      name: 'Push-up',
      group: MuscleGroup.chest,
      equipment: Equipment.bodyweight,
      met: 4.0,
    ),

    // ---- Back ----
    Exercise(
      id: 'deadlift',
      name: 'Deadlift',
      group: MuscleGroup.back,
      equipment: Equipment.barbell,
      met: 6.0,
      cues: ['Bar over midfoot', 'Brace before the pull', 'Hips and chest rise together'],
    ),
    Exercise(
      id: 'pullup',
      name: 'Pull-up',
      group: MuscleGroup.back,
      equipment: Equipment.bodyweight,
      met: 5.0,
      needs: Gear.pullupBar,
    ),
    Exercise(
      id: 'barbell_row',
      name: 'Barbell Row',
      group: MuscleGroup.back,
      equipment: Equipment.barbell,
      met: 5.0,
    ),
    Exercise(
      id: 'lat_pulldown',
      name: 'Lat Pulldown',
      group: MuscleGroup.back,
      equipment: Equipment.cable,
      met: 4.0,
    ),
    Exercise(
      id: 'seated_row',
      name: 'Seated Cable Row',
      group: MuscleGroup.back,
      equipment: Equipment.cable,
      met: 4.0,
    ),

    // ---- Legs ----
    Exercise(
      id: 'back_squat',
      name: 'Barbell Back Squat',
      group: MuscleGroup.legs,
      equipment: Equipment.barbell,
      met: 6.0,
      cues: ['Knees track toes', 'Break at hips and knees together', 'Full depth'],
    ),
    Exercise(
      id: 'leg_press',
      name: 'Leg Press',
      group: MuscleGroup.legs,
      equipment: Equipment.machine,
      met: 5.0,
    ),
    Exercise(
      id: 'rdl',
      name: 'Romanian Deadlift',
      group: MuscleGroup.legs,
      equipment: Equipment.barbell,
      met: 5.5,
    ),
    Exercise(
      id: 'walking_lunge',
      name: 'Walking Lunge',
      group: MuscleGroup.legs,
      equipment: Equipment.dumbbell,
      met: 5.0,
    ),
    Exercise(
      id: 'leg_curl',
      name: 'Leg Curl',
      group: MuscleGroup.legs,
      equipment: Equipment.machine,
      met: 3.8,
    ),
    Exercise(
      id: 'calf_raise',
      name: 'Standing Calf Raise',
      group: MuscleGroup.legs,
      equipment: Equipment.machine,
      met: 3.5,
    ),

    // ---- Shoulders ----
    Exercise(
      id: 'ohp',
      name: 'Overhead Press',
      group: MuscleGroup.shoulders,
      equipment: Equipment.barbell,
      met: 5.0,
      cues: ['Squeeze glutes', 'Head through at lockout'],
    ),
    Exercise(
      id: 'lateral_raise',
      name: 'Lateral Raise',
      group: MuscleGroup.shoulders,
      equipment: Equipment.dumbbell,
      met: 3.5,
    ),
    Exercise(
      id: 'face_pull',
      name: 'Face Pull',
      group: MuscleGroup.shoulders,
      equipment: Equipment.cable,
      met: 3.5,
    ),

    // ---- Arms ----
    Exercise(
      id: 'barbell_curl',
      name: 'Barbell Curl',
      group: MuscleGroup.arms,
      equipment: Equipment.barbell,
      met: 3.5,
    ),
    Exercise(
      id: 'hammer_curl',
      name: 'Hammer Curl',
      group: MuscleGroup.arms,
      equipment: Equipment.dumbbell,
      met: 3.5,
    ),
    Exercise(
      id: 'triceps_pushdown',
      name: 'Triceps Pushdown',
      group: MuscleGroup.arms,
      equipment: Equipment.cable,
      met: 3.5,
    ),
    Exercise(
      id: 'skullcrusher',
      name: 'Skullcrusher',
      group: MuscleGroup.arms,
      equipment: Equipment.barbell,
      met: 3.8,
    ),

    // ---- Core ----
    Exercise(
      id: 'plank',
      name: 'Plank',
      group: MuscleGroup.core,
      equipment: Equipment.bodyweight,
      met: 3.0,
    ),
    Exercise(
      id: 'hanging_leg_raise',
      name: 'Hanging Leg Raise',
      group: MuscleGroup.core,
      equipment: Equipment.bodyweight,
      met: 4.0,
      needs: Gear.pullupBar,
    ),
    Exercise(
      id: 'cable_crunch',
      name: 'Cable Crunch',
      group: MuscleGroup.core,
      equipment: Equipment.cable,
      met: 3.5,
    ),

    // ---- Cardio ----
    Exercise(
      id: 'treadmill_run',
      name: 'Treadmill Run',
      group: MuscleGroup.cardio,
      equipment: Equipment.machine,
      met: 9.8,
      isCardio: true,
    ),
    Exercise(
      id: 'cycling',
      name: 'Stationary Cycling',
      group: MuscleGroup.cardio,
      equipment: Equipment.machine,
      met: 7.0,
      isCardio: true,
    ),
    Exercise(
      id: 'rowing',
      name: 'Rowing Machine',
      group: MuscleGroup.cardio,
      equipment: Equipment.machine,
      met: 8.5,
      isCardio: true,
    ),
    Exercise(
      id: 'jump_rope',
      name: 'Jump Rope',
      group: MuscleGroup.cardio,
      equipment: Equipment.none,
      met: 11.0,
      needs: Gear.jumpRope,
      isCardio: true,
    ),
    Exercise(
      id: 'incline_walk',
      name: 'Incline Walk',
      group: MuscleGroup.cardio,
      equipment: Equipment.machine,
      met: 6.0,
      isCardio: true,
    ),

    // ---- Full body ----
    Exercise(
      id: 'burpee',
      name: 'Burpee',
      group: MuscleGroup.fullBody,
      equipment: Equipment.bodyweight,
      met: 8.0,
    ),
    Exercise(
      id: 'kb_swing',
      name: 'Kettlebell Swing',
      group: MuscleGroup.fullBody,
      equipment: Equipment.kettlebell,
      met: 7.0,
    ),

    // ---- Home pack (no equipment) ----
    ...HomeExerciseSeed.exercises,

    // ---- Dumbbell, band, kettlebell and pull-up bar basics ----
    ...GearExerciseSeed.exercises,
  ];

  static Exercise? byId(String id) => all.where((e) => e.id == id).firstOrNull;
}
