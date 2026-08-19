import 'exercise.dart';

/// One prescribed movement inside a routine.
class RoutineExercise {
  const RoutineExercise({
    required this.exerciseId,
    this.sets = 3,
    this.reps = 10,
    this.weightKg = 0,
    this.restSec = 90,
    this.durationMin = 0,
  });

  final String exerciseId;
  final int sets;
  final int reps;
  final double weightKg;
  final int restSec;

  /// Cardio only — minutes to run/cycle/row.
  final int durationMin;

  RoutineExercise copyWith({
    int? sets,
    int? reps,
    double? weightKg,
    int? restSec,
    int? durationMin,
  }) =>
      RoutineExercise(
        exerciseId: exerciseId,
        sets: sets ?? this.sets,
        reps: reps ?? this.reps,
        weightKg: weightKg ?? this.weightKg,
        restSec: restSec ?? this.restSec,
        durationMin: durationMin ?? this.durationMin,
      );

  Map<String, dynamic> toJson() => {
        'exerciseId': exerciseId,
        'sets': sets,
        'reps': reps,
        'weightKg': weightKg,
        'restSec': restSec,
        'durationMin': durationMin,
      };

  factory RoutineExercise.fromJson(Map<dynamic, dynamic> j) => RoutineExercise(
        exerciseId: j['exerciseId'] as String,
        sets: (j['sets'] as num?)?.toInt() ?? 3,
        reps: (j['reps'] as num?)?.toInt() ?? 10,
        weightKg: (j['weightKg'] as num?)?.toDouble() ?? 0,
        restSec: (j['restSec'] as num?)?.toInt() ?? 90,
        durationMin: (j['durationMin'] as num?)?.toInt() ?? 0,
      );
}

/// A saved training template. [weekdays] uses DateTime.monday..sunday (1..7)
/// and drives both the home screen "today" card and the reminder scheduler.
class Routine {
  const Routine({
    required this.id,
    required this.name,
    required this.exercises,
    this.weekdays = const [],
    this.accentIndex = 0,
    this.note = '',
  });

  final String id;
  final String name;
  final List<RoutineExercise> exercises;
  final List<int> weekdays;
  final int accentIndex;
  final String note;

  int get totalSets => exercises.fold(0, (s, e) => s + e.sets);

  /// Rough session length: working sets * (~40s work + rest) + cardio minutes.
  int get estimatedMinutes {
    var sec = 0;
    for (final e in exercises) {
      sec += e.durationMin * 60;
      sec += e.sets * (40 + e.restSec);
    }
    return (sec / 60).ceil();
  }

  Routine copyWith({
    String? name,
    List<RoutineExercise>? exercises,
    List<int>? weekdays,
    int? accentIndex,
    String? note,
  }) =>
      Routine(
        id: id,
        name: name ?? this.name,
        exercises: exercises ?? this.exercises,
        weekdays: weekdays ?? this.weekdays,
        accentIndex: accentIndex ?? this.accentIndex,
        note: note ?? this.note,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'exercises': exercises.map((e) => e.toJson()).toList(),
        'weekdays': weekdays,
        'accentIndex': accentIndex,
        'note': note,
      };

  factory Routine.fromJson(Map<dynamic, dynamic> j) => Routine(
        id: j['id'] as String,
        name: j['name'] as String,
        exercises:
            (j['exercises'] as List).map((e) => RoutineExercise.fromJson(e as Map)).toList(),
        weekdays: (j['weekdays'] as List?)?.map((e) => (e as num).toInt()).toList() ?? const [],
        accentIndex: (j['accentIndex'] as num?)?.toInt() ?? 0,
        note: j['note'] as String? ?? '',
      );
}

/// One set actually performed.
class SetLog {
  SetLog({this.reps = 0, this.weightKg = 0, this.done = false, this.rpe});

  int reps;
  double weightKg;
  bool done;
  double? rpe;

  double get volume => reps * weightKg;

  /// Epley one-rep-max estimate — powers PR detection on the progress tab.
  double get estimated1RM => reps == 0 ? 0 : weightKg * (1 + reps / 30);

  Map<String, dynamic> toJson() =>
      {'reps': reps, 'weightKg': weightKg, 'done': done, 'rpe': rpe};

  factory SetLog.fromJson(Map<dynamic, dynamic> j) => SetLog(
        reps: (j['reps'] as num?)?.toInt() ?? 0,
        weightKg: (j['weightKg'] as num?)?.toDouble() ?? 0,
        done: j['done'] as bool? ?? false,
        rpe: (j['rpe'] as num?)?.toDouble(),
      );
}

class ExerciseLog {
  ExerciseLog({required this.exerciseId, required this.sets, this.durationMin = 0});

  final String exerciseId;
  final List<SetLog> sets;
  int durationMin;

  double get volume => sets.where((s) => s.done).fold(0.0, (v, s) => v + s.volume);
  int get completedSets => sets.where((s) => s.done).length;
  double get best1RM =>
      sets.where((s) => s.done).fold(0.0, (m, s) => s.estimated1RM > m ? s.estimated1RM : m);

  Map<String, dynamic> toJson() => {
        'exerciseId': exerciseId,
        'sets': sets.map((s) => s.toJson()).toList(),
        'durationMin': durationMin,
      };

  factory ExerciseLog.fromJson(Map<dynamic, dynamic> j) => ExerciseLog(
        exerciseId: j['exerciseId'] as String,
        sets: (j['sets'] as List).map((s) => SetLog.fromJson(s as Map)).toList(),
        durationMin: (j['durationMin'] as num?)?.toInt() ?? 0,
      );
}

/// A finished (or in-progress) training session.
class WorkoutSession {
  WorkoutSession({
    required this.id,
    required this.routineId,
    required this.title,
    required this.startedAt,
    required this.logs,
    this.endedAt,
    this.caloriesBurned = 0,
    this.note = '',
  });

  final String id;
  final String routineId;
  final String title;
  final DateTime startedAt;
  DateTime? endedAt;
  final List<ExerciseLog> logs;
  double caloriesBurned;
  String note;

  bool get isFinished => endedAt != null;
  Duration get duration => (endedAt ?? DateTime.now()).difference(startedAt);
  double get totalVolume => logs.fold(0.0, (v, l) => v + l.volume);
  int get totalSets => logs.fold(0, (s, l) => s + l.completedSets);
  int get totalReps =>
      logs.fold(0, (r, l) => r + l.sets.where((s) => s.done).fold(0, (a, s) => a + s.reps));

  WorkoutSession copyWith({DateTime? endedAt, double? caloriesBurned, String? note}) =>
      WorkoutSession(
        id: id,
        routineId: routineId,
        title: title,
        startedAt: startedAt,
        logs: logs,
        endedAt: endedAt ?? this.endedAt,
        caloriesBurned: caloriesBurned ?? this.caloriesBurned,
        note: note ?? this.note,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'routineId': routineId,
        'title': title,
        'startedAt': startedAt.toIso8601String(),
        'endedAt': endedAt?.toIso8601String(),
        'logs': logs.map((l) => l.toJson()).toList(),
        'caloriesBurned': caloriesBurned,
        'note': note,
      };

  factory WorkoutSession.fromJson(Map<dynamic, dynamic> j) => WorkoutSession(
        id: j['id'] as String,
        routineId: j['routineId'] as String? ?? '',
        title: j['title'] as String? ?? 'Workout',
        startedAt: DateTime.parse(j['startedAt'] as String),
        endedAt: j['endedAt'] == null ? null : DateTime.parse(j['endedAt'] as String),
        logs: (j['logs'] as List).map((l) => ExerciseLog.fromJson(l as Map)).toList(),
        caloriesBurned: (j['caloriesBurned'] as num?)?.toDouble() ?? 0,
        note: j['note'] as String? ?? '',
      );
}

/// Convenience bundle used by the active-workout screen so the UI can show
/// exercise names without another lookup.
class ResolvedExerciseLog {
  const ResolvedExerciseLog(this.exercise, this.log);
  final Exercise exercise;
  final ExerciseLog log;
}
