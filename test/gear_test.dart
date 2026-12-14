import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymdiet/data/models/exercise.dart';
import 'package:gymdiet/data/models/user_profile.dart';
import 'package:gymdiet/data/models/workout.dart';
import 'package:gymdiet/data/seed/exercise_seed.dart';
import 'package:gymdiet/data/seed/routine_seed.dart';
import 'package:gymdiet/features/workout/presentation/gear_picker.dart';
import 'package:gymdiet/services/training/routine_adapter.dart';

void main() {
  /// Every combination of home gear, including none at all.
  final homeGear = Gear.values.where((g) => g != Gear.gym).toList();
  final combos = [
    for (var mask = 0; mask < 1 << homeGear.length; mask++)
      {
        for (var i = 0; i < homeGear.length; i++)
          if (mask & (1 << i) != 0) homeGear[i],
      },
  ];

  Exercise ex(String id) => ExerciseSeed.byId(id)!;

  group('what you can do', () {
    test('a full gym allows everything', () {
      expect(ExerciseSeed.all.every((e) => e.canDoWith({Gear.gym})), isTrue);
    });

    test('bodyweight moves that need something are not "no equipment"', () {
      for (final id in ['pullup', 'hanging_leg_raise', 'jump_rope', 'incline_db_press']) {
        expect(ex(id).home, isFalse, reason: id);
        expect(ex(id).canDoWith({}), isFalse, reason: id);
      }
      expect(ex('pullup').canDoWith({Gear.pullupBar}), isTrue);
      expect(ex('incline_db_press').canDoWith({Gear.dumbbells}), isFalse); // needs a bench
      expect(ex('pushup').canDoWith({}), isTrue);
    });

    test('each piece of gear adds moves to the library', () {
      for (final g in homeGear) {
        expect(ExerciseSeed.all.where((e) => e.gear == g), isNotEmpty, reason: g.label);
      }
    });

    test('exercise ids are unique', () {
      final ids = ExerciseSeed.all.map((e) => e.id).toList();
      expect(ids.toSet().length, ids.length);
    });
  });

  group('profile', () {
    const profile = UserProfile(
      id: 'x',
      name: 'A',
      sex: Sex.other,
      age: 30,
      heightCm: 170,
      weightKg: 70,
      goal: FitnessGoal.stayHealthy,
      activity: ActivityLevel.light,
    );

    test('profiles saved before gear existed count as a full gym', () {
      final json = profile.toJson()..remove('gear');
      expect(UserProfile.fromJson(json).gear, {Gear.gym});
    });

    test('gear round-trips, and "nothing" stays nothing', () {
      for (final g in [
        <Gear>{},
        {Gear.band, Gear.dumbbells},
      ]) {
        expect(UserProfile.fromJson(profile.copyWith(gear: g).toJson()).gear, g);
      }
    });
  });

  group('RoutineAdapter', () {
    test('pattern tables only name real exercises', () {
      for (final id in RoutineAdapter.patterns.expand((p) => p)) {
        expect(ExerciseSeed.byId(id), isNotNull, reason: id);
      }
    });

    test('leaves plans alone in a full gym', () {
      for (final r in RoutineSeed.packs.values.expand((p) => p)) {
        final a = RoutineAdapter.adapt(r.exercises, {Gear.gym});
        expect(a.changed, isFalse);
        expect(a.exercises, r.exercises);
      }
    });

    test('every starter plan works with every mix of gear', () {
      for (final r in RoutineSeed.packs.values.expand((p) => p)) {
        for (final owned in combos) {
          final why = '${r.name} with ${owned.summary}';
          final a = RoutineAdapter.adapt(r.exercises, owned);
          final ids = a.exercises.map((e) => e.exerciseId).toList();
          expect(ids.every((id) => ex(id).canDoWith(owned)), isTrue, reason: why);
          expect(ids.toSet().length, ids.length, reason: '$why repeats a move: $ids');
          // No bodyweight move trains the biceps directly, so curls are the one
          // thing that may be left out, and the swap list has to say so.
          final dropped = a.swaps.where((s) => s.to == null).map((s) => s.from.id).toList();
          expect(dropped, anyOf(isEmpty, ['barbell_curl']), reason: why);
          expect(ids.length + dropped.length, r.exercises.length, reason: why);
        }
      }
    });

    test('stays in the same movement pattern', () {
      String? swap(String id, Set<Gear> owned) => RoutineAdapter.substitute(ex(id), owned)?.id;
      expect(swap('bench_press', {Gear.dumbbells}), 'db_floor_press');
      expect(swap('bench_press', {}), 'pushup');
      expect(swap('back_squat', {Gear.kettlebell}), 'kb_goblet_squat');
      expect(swap('lat_pulldown', {Gear.band}), 'band_pulldown');
      expect(swap('lat_pulldown', {Gear.pullupBar}), 'pullup');
    });

    test('does not swap into a move that comes later in the routine', () {
      final a = RoutineAdapter.adapt(const [
        RoutineExercise(exerciseId: 'bench_press'),
        RoutineExercise(exerciseId: 'pushup'),
      ], {});
      expect(a.exercises.map((e) => e.exerciseId).toSet().length, 2);
    });

    test('rescales load, reps and cardio time', () {
      RoutineExercise one(RoutineExercise re, Set<Gear> owned) =>
          RoutineAdapter.adapt([re], owned).exercises.single;

      const bench = RoutineExercise(exerciseId: 'bench_press', sets: 4, reps: 6, weightKg: 40);
      final dumbbells = one(bench, {Gear.dumbbells});
      expect(dumbbells.weightKg, 12);
      expect(dumbbells.sets, 4);

      final bodyweight = one(bench, {});
      expect(bodyweight.weightKg, 0);
      expect(bodyweight.reps, greaterThanOrEqualTo(12));

      const walk = RoutineExercise(exerciseId: 'incline_walk', sets: 1, reps: 1, durationMin: 35);
      expect(one(walk, {}).durationMin, RoutineAdapter.maxHomeCardioMin);
    });
  });

  testWidgets('gear choices: gym and nothing are exclusive', (tester) async {
    var gear = <Gear>{Gear.gym};
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: StatefulBuilder(
              builder: (_, setState) =>
                  GearChoices(gear: gear, onChanged: (g) => setState(() => gear = g)),
            ),
          ),
        ),
      ),
    );
    Future<void> tap(String label) async {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    await tap('Dumbbells');
    expect(gear, {Gear.dumbbells});
    await tap('Resistance band');
    expect(gear, {Gear.dumbbells, Gear.band});
    await tap('Dumbbells');
    expect(gear, {Gear.band});
    await tap('Nothing, just me');
    expect(gear, isEmpty);
    await tap('Full gym');
    expect(gear, {Gear.gym});
  });
}
