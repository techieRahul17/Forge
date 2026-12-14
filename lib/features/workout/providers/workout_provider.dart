import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/utils/calorie_math.dart';
import '../../../core/utils/date_x.dart';
import '../../../data/models/exercise.dart';
import '../../../data/models/progress.dart';
import '../../../data/models/workout.dart';
import '../../../data/repositories/workout_repository.dart';
import '../../../services/training/follow_engine.dart';
import '../../devices/providers/health_provider.dart';
import '../../devices/providers/heart_provider.dart';
import '../../profile/providers/profile_provider.dart';

// ---------------------------------------------------------------- routines

class RoutineNotifier extends StateNotifier<List<Routine>> {
  RoutineNotifier(this._repo) : super(_repo.loadRoutines());

  final WorkoutRepository _repo;

  Future<void> _commit(List<Routine> next) async {
    await _repo.saveRoutines(next);
    state = next;
  }

  Future<void> add(Routine routine) => _commit([...state, routine]);

  Future<void> addAll(List<Routine> routines) => _commit([...state, ...routines]);

  Future<void> replace(Routine routine) => _commit([
    for (final r in state)
      if (r.id == routine.id) routine else r,
  ]);

  Future<void> remove(String id) => _commit(state.where((r) => r.id != id).toList());

  Future<Routine> createBlank(String name) async {
    final routine = Routine(
      id: const Uuid().v4(),
      name: name,
      exercises: const [],
      accentIndex: state.length % 5,
    );
    await add(routine);
    return routine;
  }
}

final routinesProvider = StateNotifierProvider<RoutineNotifier, List<Routine>>(
  (ref) => RoutineNotifier(ref.watch(workoutRepositoryProvider)),
);

/// Routines scheduled for today — drives the home screen's "today" card.
final todaysRoutinesProvider = Provider<List<Routine>>((ref) {
  final all = ref.watch(routinesProvider);
  final weekday = DateTime.now().weekday;
  return all.where((r) => r.weekdays.contains(weekday)).toList();
});

// ---------------------------------------------------------------- sessions

class SessionNotifier extends StateNotifier<List<WorkoutSession>> {
  SessionNotifier(this._repo) : super(_repo.loadSessions());

  final WorkoutRepository _repo;

  Future<void> save(WorkoutSession session) async {
    await _repo.addSession(session);
    state = _repo.loadSessions();
  }

  Future<void> delete(String id) async {
    await _repo.saveSessions(state.where((s) => s.id != id).toList());
    state = _repo.loadSessions();
  }
}

final sessionsProvider = StateNotifierProvider<SessionNotifier, List<WorkoutSession>>(
  (ref) => SessionNotifier(ref.watch(workoutRepositoryProvider)),
);

final lifetimeStatsProvider = Provider<LifetimeStats>((ref) {
  final repo = ref.watch(workoutRepositoryProvider);
  return repo.lifetimeStats(ref.watch(sessionsProvider));
});

final lastSessionProvider = Provider<WorkoutSession?>((ref) {
  final finished = ref.watch(sessionsProvider).where((s) => s.isFinished);
  return finished.isEmpty ? null : finished.first;
});

final trainedTodayProvider = Provider<bool>((ref) {
  final today = Dates.today();
  return ref.watch(sessionsProvider).any((s) => s.isFinished && s.startedAt.dayKey == today);
});

/// Daily volume for the progress chart, oldest first.
final volumeSeriesProvider = Provider.family<List<ChartPoint>, int>((ref, days) {
  final repo = ref.watch(workoutRepositoryProvider);
  return repo.volumeSeries(ref.watch(sessionsProvider), days: days);
});

final burnSeriesProvider = Provider.family<List<ChartPoint>, int>((ref, days) {
  final repo = ref.watch(workoutRepositoryProvider);
  return repo.burnSeries(ref.watch(sessionsProvider), days: days);
});

final muscleSplitProvider = Provider<Map<MuscleGroup, int>>((ref) {
  final repo = ref.watch(workoutRepositoryProvider);
  return repo.weeklyMuscleSplit(ref.watch(sessionsProvider));
});

// --------------------------------------------------------- active workout

/// The live session. Held separately from history so the logging screen can
/// mutate sets freely, and persisted on every change so a crash or a phone
/// call mid-workout does not lose the sets already logged.
class ActiveWorkoutNotifier extends StateNotifier<WorkoutSession?> {
  ActiveWorkoutNotifier(this._ref, this._repo) : super(_repo.loadActive());

  final Ref _ref;
  final WorkoutRepository _repo;

  double get _bodyWeight => _ref.read(profileProvider)?.weightKg ?? 75;

  Future<void> start(Routine routine) async {
    final session = WorkoutSession(
      id: const Uuid().v4(),
      routineId: routine.id,
      title: routine.name,
      startedAt: DateTime.now(),
      logs: [
        for (final re in routine.exercises)
          ExerciseLog(
            exerciseId: re.exerciseId,
            durationMin: re.durationMin,
            workSec: re.workSec,
            restSec: re.restSec,
            sets: List.generate(
              re.sets,
              (_) => SetLog(reps: _plannedReps(re), weightKg: re.weightKg),
            ),
          ),
      ],
      circuit: routine.circuit,
    );
    await _persist(session);
  }

  int _plannedReps(RoutineExercise re) {
    final e = re.workSec > 0 ? _repo.exercise(re.exerciseId) : null;
    return e == null ? re.reps : FollowPlan.repsFor(e, re.workSec);
  }

  Future<void> startEmpty(String title) => _persist(
    WorkoutSession(
      id: const Uuid().v4(),
      routineId: '',
      title: title,
      startedAt: DateTime.now(),
      logs: [],
    ),
  );

  Future<void> _persist(WorkoutSession session) async {
    session.caloriesBurned = CalorieMath.forSession(session, _bodyWeight);
    await _repo.saveActive(session);
    state = session;
  }

  Future<void> addExercise(String exerciseId) async {
    final s = state;
    if (s == null) return;
    s.logs.add(ExerciseLog(exerciseId: exerciseId, sets: [SetLog()]));
    await _persist(s);
  }

  Future<void> removeExercise(int index) async {
    final s = state;
    if (s == null) return;
    s.logs.removeAt(index);
    await _persist(s);
  }

  Future<void> addSet(int exerciseIndex) async {
    final s = state;
    if (s == null) return;
    final sets = s.logs[exerciseIndex].sets;
    // New sets inherit the last one's load — that's what lifters expect.
    final last = sets.isEmpty ? null : sets.last;
    sets.add(SetLog(reps: last?.reps ?? 10, weightKg: last?.weightKg ?? 0));
    await _persist(s);
  }

  Future<void> removeSet(int exerciseIndex, int setIndex) async {
    final s = state;
    if (s == null) return;
    s.logs[exerciseIndex].sets.removeAt(setIndex);
    await _persist(s);
  }

  Future<void> editSet(
    int exerciseIndex,
    int setIndex, {
    int? reps,
    double? weightKg,
    bool? done,
  }) async {
    final s = state;
    if (s == null) return;
    final set = s.logs[exerciseIndex].sets[setIndex];
    if (reps != null) set.reps = reps;
    if (weightKg != null) set.weightKg = weightKg;
    if (done != null) set.done = done;
    await _persist(s);
  }

  Future<void> setCardioMinutes(int exerciseIndex, int minutes) async {
    final s = state;
    if (s == null) return;
    s.logs[exerciseIndex].durationMin = minutes;
    await _persist(s);
  }

  /// Ends the session, files it into history and returns it so the celebration
  /// screen can read the final numbers.
  Future<WorkoutSession?> finish({String note = ''}) async {
    final s = state;
    if (s == null) return null;

    s.endedAt = DateTime.now();
    s.note = note;
    s.heart = _ref.read(heartProvider.notifier).end();
    s.caloriesBurned = CalorieMath.bestForSession(s, _ref.read(profileProvider));

    // Drop exercises the user never touched so history stays honest.
    s.logs.removeWhere((l) => l.completedSets == 0 && l.durationMin == 0);

    // With no strap, the watch may already have written its readings.
    final health = _ref.read(healthLinkProvider.notifier);
    if (s.heart == null) {
      await health.readHeart(s).timeout(const Duration(seconds: 3), onTimeout: () => false);
    }

    await _ref.read(sessionsProvider.notifier).save(s);
    await _repo.clearActive();
    state = null;
    unawaited(health.share(s));
    return s;
  }

  Future<void> discard() async {
    _ref.read(heartProvider.notifier).end();
    await _repo.clearActive();
    state = null;
  }
}

final activeWorkoutProvider = StateNotifierProvider<ActiveWorkoutNotifier, WorkoutSession?>(
  (ref) => ActiveWorkoutNotifier(ref, ref.watch(workoutRepositoryProvider)),
);

/// Active session logs paired with their exercise definitions, so the logging
/// UI never has to do lookups mid-build.
final activeResolvedProvider = Provider<List<ResolvedExerciseLog>>((ref) {
  final session = ref.watch(activeWorkoutProvider);
  if (session == null) return const [];
  final repo = ref.watch(workoutRepositoryProvider);
  return [
    for (final log in session.logs)
      if (repo.exercise(log.exerciseId) case final ex?) ResolvedExerciseLog(ex, log),
  ];
});

/// PRs set by a given session, for the celebration screen.
final sessionPrsProvider = Provider.family<List<PersonalRecord>, WorkoutSession>((ref, session) {
  final repo = ref.watch(workoutRepositoryProvider);
  return repo.personalRecordsIn(session, ref.watch(sessionsProvider));
});

// -------------------------------------------------------- exercise library

final exerciseSearchProvider =
    Provider.family<List<Exercise>, ({String query, MuscleGroup? group})>(
      (ref, args) =>
          ref.watch(workoutRepositoryProvider).searchExercises(args.query, group: args.group),
    );

/// Your track record on one exercise, for its guide page.
typedef ExerciseHistory = ({
  int sessions,
  double bestWeightKg,
  int bestReps,
  double best1RM,
  DateTime? lastDone,
});

final exerciseHistoryProvider = Provider.family<ExerciseHistory, String>((ref, id) {
  var sessions = 0;
  var bestW = 0.0, best1 = 0.0;
  var bestReps = 0;
  DateTime? last;
  for (final s in ref.watch(sessionsProvider)) {
    if (!s.isFinished) continue;
    var hit = false;
    for (final log in s.logs.where((l) => l.exerciseId == id)) {
      for (final set in log.sets.where((x) => x.done)) {
        hit = true;
        if (set.weightKg > bestW || (set.weightKg == bestW && set.reps > bestReps)) {
          bestW = set.weightKg;
          bestReps = set.reps;
        }
        if (set.estimated1RM > best1) best1 = set.estimated1RM;
      }
      if (log.durationMin > 0) hit = true;
    }
    if (hit) {
      sessions++;
      if (last == null || s.startedAt.isAfter(last)) last = s.startedAt;
    }
  }
  return (
    sessions: sessions,
    bestWeightKg: bestW,
    bestReps: bestReps,
    best1RM: best1,
    lastDone: last,
  );
});
