import 'package:flutter_test/flutter_test.dart';
import 'package:gymdiet/data/models/body_shape.dart';
import 'package:gymdiet/data/models/exercise.dart';
import 'package:gymdiet/data/models/exercise_guide.dart';
import 'package:gymdiet/data/models/home_workout.dart';
import 'package:gymdiet/data/seed/exercise_guide_seed.dart';
import 'package:gymdiet/data/seed/exercise_seed.dart';
import 'package:gymdiet/services/training/workout_builder.dart';

void main() {
  test('every combination fits the time, the room and the gear', () {
    const gears = [
      <Gear>{},
      {Gear.dumbbells},
      {Gear.band, Gear.pullupBar},
    ];
    for (final minutes in BuildRequest.lengths) {
      for (final focus in WorkoutFocus.values) {
        for (final level in Difficulty.values) {
          for (final quiet in [true, false]) {
            for (final small in [true, false]) {
              for (final gear in gears) {
                final r = BuildRequest(
                  minutes: minutes,
                  focus: focus,
                  level: level,
                  quiet: quiet,
                  smallSpace: small,
                  gear: gear,
                );
                final why = '${r.toJson()} $gear';
                final w = WorkoutBuilder.build(r, seed: minutes + focus.index);
                final ids = [for (final m in w.moves) m.id];
                expect(w.minutes, inInclusiveRange(minutes - 5, minutes), reason: why);
                expect(ids.length, greaterThanOrEqualTo(3), reason: why);
                expect(ids.toSet(), hasLength(ids.length), reason: why);
                expect(w.canDoWith(gear), isTrue, reason: why);
                if (quiet) {
                  expect(w.quiet, isTrue, reason: why);
                  expect(ids.any(WorkoutBuilder.loud.contains), isFalse, reason: why);
                }
                if (small) expect(ids.any(WorkoutBuilder.roomy.contains), isFalse, reason: why);
              }
            }
          }
        }
      }
    }
  });

  test('a full body session covers legs, push, pull and core', () {
    for (var seed = 0; seed < 20; seed++) {
      final w = WorkoutBuilder.build(const BuildRequest(minutes: 30), seed: seed);
      final kinds = {for (final m in w.moves) WorkoutBuilder.patternOf(m.id)};
      expect(
        kinds,
        containsAll([
          MovePattern.squat,
          MovePattern.hinge,
          MovePattern.push,
          MovePattern.pull,
          MovePattern.core,
        ]),
      );
    }
  });

  test('beginners are not handed advanced moves', () {
    for (var seed = 0; seed < 20; seed++) {
      final w = WorkoutBuilder.build(
        const BuildRequest(level: Difficulty.beginner, minutes: 20),
        seed: seed,
      );
      for (final m in w.moves) {
        expect(ExerciseGuideSeed.byId(m.id)!.difficulty, isNot(Difficulty.advanced), reason: m.id);
      }
    }
  });

  test('the same seed gives the same session, and another gives another id', () {
    const r = BuildRequest();
    final a = WorkoutBuilder.build(r, seed: 7), b = WorkoutBuilder.build(r, seed: 7);
    expect(a.id, b.id);
    expect([for (final m in a.moves) m.id], [for (final m in b.moves) m.id]);
    expect(WorkoutBuilder.build(r, seed: 8).id, isNot(a.id));
  });

  test('swapping changes one move for another of its kind', () {
    const r = BuildRequest(minutes: 20);
    final w = WorkoutBuilder.build(r, seed: 3);
    final s = WorkoutBuilder.swap(w, 0, r, seed: 4)!;
    expect(s.moves[0].id, isNot(w.moves[0].id));
    expect(WorkoutBuilder.patternOf(s.moves[0].id), WorkoutBuilder.patternOf(w.moves[0].id));
    expect([for (final m in s.moves.skip(1)) m.id], [for (final m in w.moves.skip(1)) m.id]);
    expect(s.id, isNot(w.id));
  });

  test('sore muscles get picked less', () {
    int chest(MuscleState m) {
      var n = 0;
      for (var seed = 0; seed < 60; seed++) {
        final w = WorkoutBuilder.build(
          const BuildRequest(focus: WorkoutFocus.upper, minutes: 15),
          seed: seed,
          muscles: m,
        );
        n += w.moves
            .where((x) => ExerciseGuideSeed.byId(x.id)!.primary.contains(Muscle.chest))
            .length;
      }
      return n;
    }

    expect(
      chest(const MuscleState(fresh: {Muscle.chest: 1})),
      lessThan(chest(const MuscleState())),
    );
  });

  test('choices survive being saved', () {
    const r = BuildRequest(
      minutes: 45,
      focus: WorkoutFocus.core,
      level: Difficulty.advanced,
      quiet: true,
      smallSpace: true,
    );
    expect(BuildRequest.fromJson(r.toJson()).toJson(), r.toJson());
    expect(BuildRequest.fromJson(const {}).minutes, 20);
  });

  test('every move the builder knows is in the library', () {
    for (final id in {...WorkoutBuilder.loud, ...WorkoutBuilder.roomy}) {
      expect(ExerciseSeed.byId(id), isNotNull, reason: id);
      expect(() => WorkoutBuilder.patternOf(id), returnsNormally, reason: id);
    }
  });
}
