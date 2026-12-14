import 'package:flutter_test/flutter_test.dart';
import 'package:gymdiet/core/utils/calorie_math.dart';
import 'package:gymdiet/data/models/exercise.dart';
import 'package:gymdiet/data/models/home_workout.dart';
import 'package:gymdiet/data/models/workout.dart';
import 'package:gymdiet/data/seed/exercise_seed.dart';
import 'package:gymdiet/data/seed/home_workout_seed.dart';
import 'package:gymdiet/services/training/follow_engine.dart';

WorkoutSession _session(Routine r) => WorkoutSession(
  id: 's',
  routineId: r.id,
  title: r.name,
  startedAt: DateTime(2026),
  circuit: r.circuit,
  logs: [
    for (final e in r.exercises)
      ExerciseLog(
        exerciseId: e.exerciseId,
        workSec: e.workSec,
        restSec: e.restSec,
        sets: [for (var i = 0; i < e.sets; i++) SetLog(reps: e.reps, weightKg: e.weightKg)],
      ),
  ],
);

List<FollowStep> _work(Routine r) => FollowPlan.build(
  _session(r),
  lookup: ExerciseSeed.byId,
).where((s) => s.phase == FollowPhase.work).toList();

void main() {
  test('every move exists and ids are unique', () {
    expect(HomeWorkoutSeed.all.map((w) => w.id).toSet(), hasLength(HomeWorkoutSeed.all.length));
    for (final w in HomeWorkoutSeed.all) {
      expect(w.moves.map((m) => m.id).toSet(), hasLength(w.moves.length), reason: w.id);
      for (final m in w.moves) {
        expect(ExerciseSeed.byId(m.id), isNotNull, reason: '${w.id}: ${m.id}');
      }
      expect(w.gear, isNot(contains(Gear.gym)), reason: w.id);
      expect(w.minutes, inInclusiveRange(5, 50), reason: '${w.id} ${w.minutes}');
    }
  });

  test('quiet workouts have no jumping', () {
    const loud = {
      'jump_squat',
      'tuck_jump',
      'burpee',
      'jumping_jacks',
      'high_knees',
      'butt_kicks',
      'jump_rope',
      'mountain_climber',
    };
    for (final w in HomeWorkoutSeed.all.where((w) => w.quiet)) {
      expect(w.moves.map((m) => m.id).toSet().intersection(loud), isEmpty, reason: w.id);
    }
  });

  test('names that promise a length keep to it', () {
    int min(String id) => HomeWorkoutSeed.byId(id)!.minutes;
    expect(min('seven'), inInclusiveRange(7, 8));
    expect(min('full_20'), inInclusiveRange(17, 22));
    expect(min('hiit_15'), inInclusiveRange(14, 16));
    expect(min('tabata'), 16);
    expect(min('core_10'), inInclusiveRange(9, 11));
    expect(min('kb_swing_10'), 10);
  });

  test('a circuit goes round by round and uses its own rests and times', () {
    final r = HomeWorkoutSeed.byId('tabata')!.toRoutine();
    final work = _work(r);
    expect(work, hasLength(32));
    expect(work.take(5).map((s) => s.exercise.id), [
      'jump_squat',
      'mountain_climber',
      'burpee',
      'high_knees',
      'jump_squat',
    ]);
    expect(work.every((s) => s.holdSec == 20 && !s.counted && !s.minutes), isTrue);
    final rest = FollowPlan.build(
      _session(r),
      lookup: ExerciseSeed.byId,
    ).firstWhere((s) => s.phase == FollowPhase.rest);
    expect(rest.duration, const Duration(seconds: 10));
  });

  test('straight sets finish one move before the next', () {
    final work = _work(HomeWorkoutSeed.byId('legs_glutes')!.toRoutine());
    expect(work.take(3).map((s) => s.exercise.id).toSet(), {'bulgarian_split_squat'});
  });

  test('timed moves burn calories even when the exercise is usually logged in minutes', () {
    final s = _session(HomeWorkoutSeed.byId('hiit_15')!.toRoutine());
    expect(CalorieMath.forSession(s, 75), 0);
    for (final l in s.logs) {
      for (final set in l.sets) {
        set.done = true;
      }
    }
    expect(CalorieMath.forSession(s, 75), inInclusiveRange(70, 180));
  });

  test('a session survives being saved and loaded', () {
    final s = _session(HomeWorkoutSeed.byId('seven')!.toRoutine());
    final back = WorkoutSession.fromJson(s.toJson());
    expect(back.circuit, isTrue);
    expect(back.logs.first.workSec, 30);
    expect(back.logs.first.restSec, 10);
  });

  test('plans get harder, then ease off in the last week', () {
    final p = HomeWorkoutSeed.planById('lean')!;
    expect(p.total, 24);
    final first = p.session(0);
    final mid = p.session(p.perWeek * 3);
    final last = p.session(p.perWeek * 5);
    expect(mid.totalSets, greaterThan(first.totalSets));
    expect(mid.exercises.first.reps, greaterThan(first.exercises.first.reps));
    expect(last.totalSets, first.totalSets);
    expect(p.isDeload(5), isTrue);
  });

  test('plan progress comes from history and ignores earlier runs', () {
    final p = HomeWorkoutSeed.planById('start')!;
    WorkoutSession at(int i, DateTime t) => WorkoutSession(
      id: '$i$t',
      routineId: p.sessionId(i),
      title: '',
      startedAt: t,
      endedAt: t,
      logs: [],
    );
    final sessions = [at(0, DateTime(2026, 2)), at(1, DateTime(2026, 2, 3)), at(5, DateTime(2025))];
    expect(p.done(sessions, DateTime(2026, 2)), {0, 1});
  });

  test('find never offers gear you do not own or noise you cannot make', () {
    for (final w in HomeWorkoutSeed.find(owned: const {}, quiet: true)) {
      expect(w.gear, isEmpty);
      expect(w.quiet, isTrue);
    }
    final ten = HomeWorkoutSeed.find(owned: const {}, minutes: 10).first;
    expect(ten.minutes, inInclusiveRange(7, 12));
    expect(
      HomeWorkoutSeed.find(
        owned: const {Gear.kettlebell},
        focus: WorkoutFocus.cardio,
      ).any((w) => w.id == 'kb_swing_10'),
      isTrue,
    );
  });
}
