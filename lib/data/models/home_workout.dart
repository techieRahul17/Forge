import '../seed/exercise_seed.dart';
import 'exercise.dart';
import 'exercise_guide.dart';
import 'workout.dart';

enum WorkoutFocus { fullBody, lower, upper, core, cardio, mobility }

extension WorkoutFocusX on WorkoutFocus {
  String get label => switch (this) {
    WorkoutFocus.fullBody => 'Full body',
    WorkoutFocus.lower => 'Legs and glutes',
    WorkoutFocus.upper => 'Upper body',
    WorkoutFocus.core => 'Core',
    WorkoutFocus.cardio => 'Cardio',
    WorkoutFocus.mobility => 'Mobility',
  };
}

/// One move in a ready-made workout: work for a time, or count reps.
class Move {
  const Move.time(this.id, this.workSec) : reps = 0, weightKg = 0;
  const Move.reps(this.id, this.reps, {this.weightKg = 0}) : workSec = 0;

  final String id;
  final int workSec;
  final int reps;
  final double weightKg;
}

/// A ready-made session that needs no gym.
///
/// It turns into an ordinary [Routine], so the logger, the follow-along player
/// and the coach need no special case for it.
class HomeWorkout {
  const HomeWorkout({
    required this.id,
    required this.name,
    required this.blurb,
    required this.focus,
    required this.level,
    required this.rounds,
    required this.restSec,
    required this.moves,
    this.quiet = false,
    this.circuit = true,
  });

  final String id;
  final String name;
  final String blurb;
  final WorkoutFocus focus;
  final Difficulty level;
  final int rounds;
  final int restSec;
  final List<Move> moves;

  /// No jumping, so nobody downstairs hears it.
  final bool quiet;
  final bool circuit;

  static const idPrefix = 'home:';

  /// Gear needed, worked out from the moves so it can never be wrong.
  Set<Gear> get gear => {for (final m in moves) ?ExerciseSeed.byId(m.id)?.gear};

  bool canDoWith(Set<Gear> owned) => owned.hasGym || owned.containsAll(gear);

  int get minutes => toRoutine().estimatedMinutes;

  Routine toRoutine({String? id, String? name, int extraRounds = 0, double effort = 1}) => Routine(
    id: id ?? '$idPrefix${this.id}',
    name: name ?? this.name,
    note: blurb,
    circuit: circuit,
    exercises: [
      for (final m in moves)
        RoutineExercise(
          exerciseId: m.id,
          sets: rounds + extraRounds,
          reps: m.reps == 0 ? 1 : (m.reps * effort).round(),
          weightKg: m.weightKg,
          restSec: restSec,
          // To the nearest five, so the player never counts 33 seconds.
          workSec: m.workSec == 0 ? 0 : (m.workSec * effort / 5).round() * 5,
        ),
    ],
  );
}

/// Several weeks of [HomeWorkout]s in order, a little harder each week.
class HomePlan {
  const HomePlan({
    required this.id,
    required this.name,
    required this.blurb,
    required this.level,
    required this.weeks,
    required this.pattern,
  });

  final String id;
  final String name;
  final String blurb;
  final Difficulty level;
  final int weeks;

  /// The workouts of one week, in order.
  final List<HomeWorkout> pattern;

  static const idPrefix = 'plan:';

  int get perWeek => pattern.length;
  int get total => weeks * perWeek;
  Set<Gear> get gear => {for (final w in pattern) ...w.gear};
  bool get quiet => pattern.every((w) => w.quiet);
  bool canDoWith(Set<Gear> owned) => owned.hasGym || owned.containsAll(gear);

  int weekOf(int index) => index ~/ perWeek;
  HomeWorkout workoutAt(int index) => pattern[index % perWeek];
  String sessionId(int index) => '$idPrefix$id:$index';

  /// The last week of a plan of four weeks or more eases off, to finish fresh.
  bool isDeload(int week) => weeks >= 4 && week == weeks - 1;

  /// Five percent more work each week and an extra round from halfway.
  Routine session(int index) {
    final week = weekOf(index);
    final easy = isDeload(week);
    return workoutAt(index).toRoutine(
      id: sessionId(index),
      extraRounds: !easy && weeks > 2 && week * 2 >= weeks ? 1 : 0,
      effort: easy ? 1 : 1 + 0.05 * week,
    );
  }

  /// Session numbers finished since [since], read straight from history.
  Set<int> done(Iterable<WorkoutSession> sessions, DateTime since) => {
    for (final s in sessions)
      if (s.isFinished && s.routineId.startsWith('$idPrefix$id:') && !s.startedAt.isBefore(since))
        ?int.tryParse(s.routineId.split(':').last),
  };
}
