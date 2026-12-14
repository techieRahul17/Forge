import '../models/workout.dart';

/// Templates offered at the end of onboarding so the user's first day already
/// has a plan waiting.
abstract final class RoutineSeed {
  static const pushPullLegs = <Routine>[
    Routine(
      id: 'ppl_push',
      name: 'Push Day',
      accentIndex: 0,
      weekdays: [DateTime.monday, DateTime.thursday],
      note: 'Chest, shoulders, triceps. Leave 1-2 reps in the tank on every set.',
      exercises: [
        RoutineExercise(exerciseId: 'bench_press', sets: 4, reps: 6, weightKg: 40, restSec: 150),
        RoutineExercise(exerciseId: 'ohp', sets: 3, reps: 8, weightKg: 25, restSec: 120),
        RoutineExercise(exerciseId: 'incline_db_press', sets: 3, reps: 10, weightKg: 16),
        RoutineExercise(exerciseId: 'lateral_raise', sets: 3, reps: 15, weightKg: 7, restSec: 60),
        RoutineExercise(
          exerciseId: 'triceps_pushdown',
          sets: 3,
          reps: 12,
          weightKg: 20,
          restSec: 60,
        ),
      ],
    ),
    Routine(
      id: 'ppl_pull',
      name: 'Pull Day',
      accentIndex: 1,
      weekdays: [DateTime.tuesday, DateTime.friday],
      note: 'Back and biceps. Pull with the elbows, not the hands.',
      exercises: [
        RoutineExercise(exerciseId: 'deadlift', sets: 3, reps: 5, weightKg: 70, restSec: 180),
        RoutineExercise(exerciseId: 'pullup', sets: 4, reps: 8, restSec: 120),
        RoutineExercise(exerciseId: 'barbell_row', sets: 3, reps: 10, weightKg: 40),
        RoutineExercise(exerciseId: 'face_pull', sets: 3, reps: 15, weightKg: 15, restSec: 60),
        RoutineExercise(exerciseId: 'barbell_curl', sets: 3, reps: 12, weightKg: 20, restSec: 60),
      ],
    ),
    Routine(
      id: 'ppl_legs',
      name: 'Leg Day',
      accentIndex: 2,
      weekdays: [DateTime.wednesday, DateTime.saturday],
      note: 'The day everyone skips. You do not.',
      exercises: [
        RoutineExercise(exerciseId: 'back_squat', sets: 4, reps: 6, weightKg: 60, restSec: 180),
        RoutineExercise(exerciseId: 'rdl', sets: 3, reps: 8, weightKg: 50, restSec: 150),
        RoutineExercise(exerciseId: 'leg_press', sets: 3, reps: 12, weightKg: 100),
        RoutineExercise(exerciseId: 'leg_curl', sets: 3, reps: 12, weightKg: 30, restSec: 60),
        RoutineExercise(exerciseId: 'calf_raise', sets: 4, reps: 15, weightKg: 40, restSec: 45),
      ],
    ),
  ];

  static const fullBody = <Routine>[
    Routine(
      id: 'fb_a',
      name: 'Full Body A',
      accentIndex: 0,
      weekdays: [DateTime.monday, DateTime.thursday],
      note: 'Three days a week is plenty when every session is hard.',
      exercises: [
        RoutineExercise(exerciseId: 'back_squat', sets: 3, reps: 8, weightKg: 50, restSec: 150),
        RoutineExercise(exerciseId: 'bench_press', sets: 3, reps: 8, weightKg: 35, restSec: 120),
        RoutineExercise(exerciseId: 'barbell_row', sets: 3, reps: 10, weightKg: 35),
        RoutineExercise(exerciseId: 'plank', sets: 3, reps: 1, restSec: 60),
      ],
    ),
    Routine(
      id: 'fb_b',
      name: 'Full Body B',
      accentIndex: 3,
      weekdays: [DateTime.wednesday, DateTime.saturday],
      exercises: [
        RoutineExercise(exerciseId: 'deadlift', sets: 3, reps: 5, weightKg: 60, restSec: 180),
        RoutineExercise(exerciseId: 'ohp', sets: 3, reps: 8, weightKg: 20, restSec: 120),
        RoutineExercise(exerciseId: 'lat_pulldown', sets: 3, reps: 12, weightKg: 35),
        RoutineExercise(exerciseId: 'walking_lunge', sets: 3, reps: 12, weightKg: 12),
      ],
    ),
  ];

  static const fatLoss = <Routine>[
    Routine(
      id: 'fl_metcon',
      name: 'Metcon Burner',
      accentIndex: 2,
      weekdays: [DateTime.monday, DateTime.wednesday, DateTime.friday],
      note: 'Short rests. Keep the heart rate up the whole session.',
      exercises: [
        RoutineExercise(exerciseId: 'kb_swing', sets: 4, reps: 15, weightKg: 16, restSec: 45),
        RoutineExercise(exerciseId: 'burpee', sets: 4, reps: 12, restSec: 45),
        RoutineExercise(exerciseId: 'walking_lunge', sets: 3, reps: 20, weightKg: 10, restSec: 45),
        RoutineExercise(exerciseId: 'rowing', sets: 1, reps: 1, durationMin: 12, restSec: 0),
      ],
    ),
    Routine(
      id: 'fl_cardio',
      name: 'Steady Cardio',
      accentIndex: 4,
      weekdays: [DateTime.tuesday, DateTime.saturday],
      exercises: [
        RoutineExercise(exerciseId: 'incline_walk', sets: 1, reps: 1, durationMin: 35, restSec: 0),
        RoutineExercise(exerciseId: 'plank', sets: 3, reps: 1, restSec: 45),
      ],
    ),
  ];

  /// The starter packs surfaced on the onboarding "pick your plan" step.
  static const packs = <String, List<Routine>>{
    'Push / Pull / Legs': pushPullLegs,
    'Full Body 3x': fullBody,
    'Fat Loss Circuit': fatLoss,
  };
}
