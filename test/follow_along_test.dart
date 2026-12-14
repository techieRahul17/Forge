import 'package:flutter_test/flutter_test.dart';
import 'package:gymdiet/data/models/workout.dart';
import 'package:gymdiet/data/seed/exercise_seed.dart';
import 'package:gymdiet/data/seed/routine_seed.dart';
import 'package:gymdiet/services/training/follow_engine.dart';
import 'package:gymdiet/services/voice/voice_coach.dart';

void main() {
  WorkoutSession session(List<ExerciseLog> logs) =>
      WorkoutSession(id: 's', routineId: 'r', title: 'Test', startedAt: DateTime(2026), logs: logs);

  ExerciseLog sets(String id, int n, {int reps = 5, double kg = 0}) => ExerciseLog(
    exerciseId: id,
    sets: List.generate(n, (_) => SetLog(reps: reps, weightKg: kg)),
  );

  List<FollowStep> plan(List<ExerciseLog> logs, {Map<String, int> rests = const {}}) =>
      FollowPlan.build(session(logs), lookup: ExerciseSeed.byId, rests: rests);

  /// Runs to the end in small steps, like a real ticker.
  void run(FollowEngine e, {int ms = 50, Duration limit = const Duration(hours: 3)}) {
    var t = Duration.zero;
    while (!e.isDone && t < limit) {
      e.tick(Duration(milliseconds: ms));
      t += Duration(milliseconds: ms);
    }
    expect(e.isDone, isTrue, reason: 'never finished');
  }

  group('plan', () {
    test('is ready, work, rest, work, with no rest after the last set', () {
      final steps = plan([sets('pushup', 2)], rests: {'pushup': 45});
      expect(steps.map((s) => s.phase), [
        FollowPhase.ready,
        FollowPhase.work,
        FollowPhase.rest,
        FollowPhase.work,
      ]);
      expect(steps[2].duration, const Duration(seconds: 45));
      expect(steps[2].setIndex, 1, reason: 'rest previews the next set');
    });

    test('rest previews the next exercise', () {
      final steps = plan([sets('pushup', 1), sets('air_squat', 1)]);
      expect(steps[2].phase, FollowPhase.rest);
      expect(steps[2].exercise.id, 'air_squat');
    });

    test('skips finished sets, so a session can be resumed', () {
      final log = sets('pushup', 3);
      log.sets.first.done = true;
      final steps = plan([log]);
      expect(steps.where((s) => s.phase == FollowPhase.work).map((s) => s.setIndex), [1, 2]);
    });

    test('is empty when nothing is left', () {
      final log = sets('pushup', 1);
      log.sets.first.done = true;
      expect(plan([log]), isEmpty);
      expect(plan([]), isEmpty);
    });

    test('a plank counts seconds, even when the routine says one rep', () {
      final s = plan([sets('plank', 1, reps: 1)])[1];
      expect(s.counted, isFalse);
      expect(s.holdSec, 40); // middle of 20-60
      expect(plan([sets('plank', 1, reps: 45)])[1].holdSec, 45);
    });

    test('tempo like "2s down, 1s up" is not mistaken for a hold', () {
      expect(plan([sets('pushup', 1)])[1].counted, isTrue);
    });

    test('every exercise and starter routine produces a playable plan', () {
      for (final e in ExerciseSeed.all) {
        final log = e.isCardio
            ? ExerciseLog(exerciseId: e.id, sets: [], durationMin: 5)
            : sets(e.id, 1, reps: 10);
        final steps = plan([log]);
        expect(steps, hasLength(2), reason: e.id);
        expect(steps[1].duration, greaterThan(const Duration(seconds: 4)), reason: e.id);
      }
      for (final r in [...RoutineSeed.pushPullLegs, ...RoutineSeed.fullBody]) {
        expect(
          plan([
            for (final e in r.exercises)
              ExerciseLog(
                exerciseId: e.exerciseId,
                durationMin: e.durationMin,
                sets: List.generate(e.sets, (_) => SetLog(reps: e.reps)),
              ),
          ]),
          isNotEmpty,
          reason: r.name,
        );
      }
    });
  });

  group('engine', () {
    test('logs every set once and finishes', () {
      final done = <(int, int)>[];
      var finished = 0;
      final e = FollowEngine(
        plan([sets('pushup', 2), sets('plank', 1, reps: 20)]),
        onWorkDone: (s, _) => done.add((s.exerciseIndex, s.setIndex)),
        onCue: (c) => finished += c is FinishedCue ? 1 : 0,
      )..start();
      run(e);
      expect(done, [(0, 0), (0, 1), (1, 0)]);
      expect(finished, 1);
      expect(e.workPassed, e.workTotal);
    });

    test('counts each rep exactly once', () {
      final reps = <int>[];
      final e = FollowEngine(
        plan([sets('pushup', 1, reps: 8)]),
        onCue: (c) {
          if (c is RepCue) reps.add(c.rep);
        },
      );
      run(e, ms: 16);
      expect(reps, [1, 2, 3, 4, 5, 6, 7, 8]);
    });

    test('counts down three, two, one before work starts', () {
      final heard = <int>[];
      final e = FollowEngine(
        plan([sets('pushup', 1)]),
        onCue: (c) {
          if (c is CountdownCue) heard.add(c.seconds);
        },
      );
      while (e.phase == FollowPhase.ready) {
        e.tick(const Duration(milliseconds: 16));
      }
      expect(heard, [3, 2, 1]);
    });

    test('pause stops the clock', () {
      final e = FollowEngine(plan([sets('pushup', 1)]))..togglePause();
      e.tick(const Duration(seconds: 30));
      expect(e.elapsed, Duration.zero);
      e.togglePause();
      e.tick(const Duration(seconds: 1));
      expect(e.secondsLeft, 9);
    });

    test('a skipped set is not logged', () {
      var logged = 0, skipped = 0;
      final e = FollowEngine(
        plan([sets('pushup', 1)]),
        onWorkDone: (_, _) => logged++,
        onWorkSkipped: (_) => skipped++,
      );
      e.skipSet(); // does nothing while getting ready
      expect(e.phase, FollowPhase.ready);
      e.finishEarly();
      e.skipSet();
      expect((logged, skipped, e.isDone), (0, 1, true));
    });

    test('rest can be extended, work cannot', () {
      final e = FollowEngine(plan([sets('pushup', 2)], rests: {'pushup': 30}));
      e.finishEarly();
      final work = e.length;
      e.addRest(const Duration(seconds: 15));
      expect(e.length, work);
      e.finishEarly();
      e.addRest(const Duration(seconds: 15));
      expect(e.secondsLeft, 45);
    });

    test('back restarts the step, then goes to the one before', () {
      final e = FollowEngine(plan([sets('pushup', 1)]))..finishEarly();
      e.tick(const Duration(seconds: 4));
      e.back();
      expect((e.phase, e.elapsed), (FollowPhase.work, Duration.zero));
      e.back();
      expect(e.phase, FollowPhase.ready);
    });
  });

  group('voice', () {
    String? step(FollowPhase p, List<ExerciseLog> logs, {bool fresh = true}) =>
        VoiceCoach.lineFor(StepCue(plan(logs).firstWhere((s) => s.phase == p), newExercise: fresh));

    test('says what is coming', () {
      expect(step(FollowPhase.ready, [sets('pushup', 1)]), 'Get ready. Push-up, 5 reps.');
      expect(
        step(FollowPhase.ready, [sets('plank', 1, reps: 45)]),
        'Get ready. Plank, 45 seconds.',
      );
      expect(step(FollowPhase.work, [sets('pushup', 1)]), 'Go');
      expect(step(FollowPhase.rest, [sets('pushup', 2)], fresh: false), 'Rest. Set 2 is next.');
    });

    test('counts slow reps aloud but only every fifth fast one', () {
      String? rep(int r, int ms) => VoiceCoach.lineFor(RepCue(r, 12, Duration(milliseconds: ms)));
      expect([rep(1, 2800), rep(11, 2800), rep(12, 2800)], ['1', 'Last one', null]);
      expect([rep(4, 700), rep(5, 700)], [null, '5']);
    });
  });
}
