import '../../core/utils/date_x.dart';
import '../models/exercise.dart';
import '../models/progress.dart';
import '../models/workout.dart';
import '../seed/exercise_seed.dart';
import 'local_store.dart';

class WorkoutRepository {
  WorkoutRepository(this._store);
  final LocalStore _store;

  // ---- Exercise library ----

  List<Exercise> allExercises() => ExerciseSeed.all;

  Exercise? exercise(String id) => ExerciseSeed.byId(id);

  List<Exercise> searchExercises(String query, {MuscleGroup? group}) {
    final needle = query.trim().toLowerCase();
    return ExerciseSeed.all.where((e) {
      final matchesGroup = group == null || e.group == group;
      final matchesText =
          needle.isEmpty ||
          e.name.toLowerCase().contains(needle) ||
          e.group.label.toLowerCase().contains(needle) ||
          (e.home && 'home'.contains(needle));
      return matchesGroup && matchesText;
    }).toList();
  }

  // ---- Routines ----

  List<Routine> loadRoutines() =>
      _store.getList(LocalStore.kRoutines).map(Routine.fromJson).toList();

  Future<void> saveRoutines(List<Routine> routines) =>
      _store.putList(LocalStore.kRoutines, routines.map((r) => r.toJson()).toList());

  /// Routines scheduled for [weekday] (DateTime.monday..sunday).
  List<Routine> routinesFor(int weekday, {List<Routine>? from}) =>
      (from ?? loadRoutines()).where((r) => r.weekdays.contains(weekday)).toList();

  // ---- Sessions ----

  List<WorkoutSession> loadSessions() {
    final list = _store.getList(LocalStore.kSessions).map(WorkoutSession.fromJson).toList();
    list.sort((a, b) => b.startedAt.compareTo(a.startedAt));
    return list;
  }

  Future<void> saveSessions(List<WorkoutSession> sessions) =>
      _store.putList(LocalStore.kSessions, sessions.map((s) => s.toJson()).toList());

  Future<void> addSession(WorkoutSession session) async {
    final all = loadSessions()..removeWhere((s) => s.id == session.id);
    all.add(session);
    await saveSessions(all);
  }

  // ---- Active (in-progress) session, survives app restart ----

  WorkoutSession? loadActive() {
    final map = _store.getMap(LocalStore.kActiveSession);
    return map == null ? null : WorkoutSession.fromJson(map);
  }

  Future<void> saveActive(WorkoutSession session) =>
      _store.putMap(LocalStore.kActiveSession, session.toJson());

  Future<void> clearActive() => _store.delete(LocalStore.kActiveSession);

  // ---- Derived analytics ----

  /// Best estimated 1RM per exercise across all finished sessions before [before].
  Map<String, double> bestOneRepMaxes(List<WorkoutSession> sessions, {DateTime? before}) {
    final best = <String, double>{};
    for (final s in sessions) {
      if (!s.isFinished) continue;
      if (before != null && !s.startedAt.isBefore(before)) continue;
      for (final l in s.logs) {
        final v = l.best1RM;
        if (v > (best[l.exerciseId] ?? 0)) best[l.exerciseId] = v;
      }
    }
    return best;
  }

  /// PRs set by [session], comparing against everything logged before it.
  List<PersonalRecord> personalRecordsIn(WorkoutSession session, List<WorkoutSession> history) {
    final priorBest = bestOneRepMaxes(
      history.where((s) => s.id != session.id).toList(),
      before: session.startedAt,
    );
    final prs = <PersonalRecord>[];
    for (final l in session.logs) {
      final value = l.best1RM;
      if (value <= 0) continue;
      final previous = priorBest[l.exerciseId] ?? 0;
      if (value > previous + 0.01) {
        prs.add(
          PersonalRecord(
            exerciseId: l.exerciseId,
            exerciseName: exercise(l.exerciseId)?.name ?? l.exerciseId,
            value: value,
            previous: previous,
            achievedAt: session.endedAt ?? session.startedAt,
          ),
        );
      }
    }
    prs.sort((a, b) => b.delta.compareTo(a.delta));
    return prs;
  }

  /// How many times the user has beaten their own best on any lift.
  ///
  /// Replays history oldest-first tracking the running best per exercise, so
  /// this is a single pass rather than re-deriving PRs per session.
  int lifetimePrCount(List<WorkoutSession> sessions) {
    final ordered = sessions.where((s) => s.isFinished).toList()
      ..sort((a, b) => a.startedAt.compareTo(b.startedAt));
    final best = <String, double>{};
    var count = 0;
    for (final s in ordered) {
      for (final l in s.logs) {
        final v = l.best1RM;
        if (v <= 0) continue;
        if (v > (best[l.exerciseId] ?? 0) + 0.01) {
          // The very first entry for a lift is a baseline, not a record.
          if (best.containsKey(l.exerciseId)) count++;
          best[l.exerciseId] = v;
        }
      }
    }
    return count;
  }

  /// Volume lifted inside a trailing [window] — drives the avatar's "pump".
  double volumeSince(List<WorkoutSession> sessions, Duration window) {
    final cutoff = DateTime.now().subtract(window);
    return sessions
        .where((s) => s.isFinished && s.startedAt.isAfter(cutoff))
        .fold(0.0, (v, s) => v + s.totalVolume);
  }

  LifetimeStats lifetimeStats(List<WorkoutSession> sessions) {
    final finished = sessions.where((s) => s.isFinished).toList();
    var volume = 0.0, kcal = 0.0, metres = 0.0;
    var sets = 0, reps = 0, minutes = 0;
    for (final s in finished) {
      volume += s.totalVolume;
      metres += s.activity?.distanceM ?? 0;
      kcal += s.caloriesBurned;
      sets += s.totalSets;
      reps += s.totalReps;
      minutes += s.duration.inMinutes;
    }
    final streaks = _streaks(finished);
    return LifetimeStats(
      totalVolumeKg: volume,
      totalCaloriesBurned: kcal,
      totalWorkouts: finished.length,
      totalSets: sets,
      totalReps: reps,
      totalMinutes: minutes,
      totalDistanceKm: metres / 1000,
      currentStreak: streaks.$1,
      longestStreak: streaks.$2,
    );
  }

  /// (current, longest) run of consecutive days containing a finished workout.
  (int, int) _streaks(List<WorkoutSession> finished) {
    if (finished.isEmpty) return (0, 0);
    final days = finished.map((s) => s.startedAt.dayKey).toSet().toList()..sort();
    var longest = 1, run = 1;
    for (var i = 1; i < days.length; i++) {
      final prev = DateTime.parse(days[i - 1]);
      final cur = DateTime.parse(days[i]);
      if (cur.difference(prev).inDays == 1) {
        run++;
        if (run > longest) longest = run;
      } else {
        run = 1;
      }
    }

    // The current streak is only alive if the last workout was today or yesterday.
    final last = DateTime.parse(days.last);
    final gap = DateTime.now().startOfDay.difference(last).inDays;
    if (gap > 1) return (0, longest);

    var current = 1;
    for (var i = days.length - 1; i > 0; i--) {
      final prev = DateTime.parse(days[i - 1]);
      final cur = DateTime.parse(days[i]);
      if (cur.difference(prev).inDays == 1) {
        current++;
      } else {
        break;
      }
    }
    return (current, longest);
  }

  /// Daily volume totals for the last [days] days, oldest first.
  List<ChartPoint> volumeSeries(List<WorkoutSession> sessions, {int days = 30}) {
    final buckets = <String, double>{};
    for (final s in sessions.where((s) => s.isFinished)) {
      buckets.update(s.startedAt.dayKey, (v) => v + s.totalVolume, ifAbsent: () => s.totalVolume);
    }
    final range = Dates.lastNDays(days);
    return [
      for (var i = 0; i < range.length; i++)
        ChartPoint(
          i.toDouble(),
          buckets[range[i].dayKey] ?? 0,
          label: Dates.weekdayShort(range[i].weekday),
        ),
    ];
  }

  /// Daily calories burned for the last [days] days, oldest first.
  List<ChartPoint> burnSeries(List<WorkoutSession> sessions, {int days = 30}) {
    final buckets = <String, double>{};
    for (final s in sessions.where((s) => s.isFinished)) {
      buckets.update(
        s.startedAt.dayKey,
        (v) => v + s.caloriesBurned,
        ifAbsent: () => s.caloriesBurned,
      );
    }
    final range = Dates.lastNDays(days);
    return [
      for (var i = 0; i < range.length; i++)
        ChartPoint(
          i.toDouble(),
          buckets[range[i].dayKey] ?? 0,
          label: Dates.weekdayShort(range[i].weekday),
        ),
    ];
  }

  /// Sets per muscle group over the trailing week — feeds the balance radar.
  Map<MuscleGroup, int> weeklyMuscleSplit(List<WorkoutSession> sessions) {
    final cutoff = DateTime.now().subtract(const Duration(days: 7));
    final split = {for (final g in MuscleGroup.values) g: 0};
    for (final s in sessions.where((s) => s.isFinished && s.startedAt.isAfter(cutoff))) {
      for (final l in s.logs) {
        final ex = exercise(l.exerciseId);
        if (ex == null) continue;
        split[ex.group] = (split[ex.group] ?? 0) + l.completedSets;
      }
    }
    return split;
  }
}
