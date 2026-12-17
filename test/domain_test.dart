import 'package:flutter_test/flutter_test.dart';
import 'package:gymdiet/core/utils/calorie_math.dart';
import 'package:gymdiet/core/utils/date_x.dart';
import 'package:gymdiet/core/utils/formatters.dart';
import 'package:gymdiet/data/models/avatar.dart';
import 'package:gymdiet/data/models/nutrition.dart';
import 'package:gymdiet/data/models/social.dart';
import 'package:gymdiet/data/models/user_profile.dart';
import 'package:gymdiet/data/models/workout.dart';
import 'package:gymdiet/data/seed/exercise_seed.dart';
import 'package:gymdiet/data/seed/food_seed.dart';

/// Domain-layer tests. Everything here is pure Dart — no Flutter bindings, no
/// Hive, no network — so `flutter test` runs it in a second.
void main() {
  const athlete = UserProfile(
    id: 'test',
    name: 'Test',
    sex: Sex.male,
    age: 25,
    heightCm: 178,
    weightKg: 80,
    goal: FitnessGoal.buildMuscle,
    activity: ActivityLevel.moderate,
  );

  group('UserProfile metrics', () {
    test('BMI and band', () {
      expect(athlete.bmi, closeTo(25.25, 0.05));
      expect(athlete.bmiBand, 'Overweight');
    });

    test('Mifflin-St Jeor BMR', () {
      // 10*80 + 6.25*178 - 5*25 + 5 = 1792.5
      expect(athlete.bmr, closeTo(1792.5, 0.1));
    });

    test('TDEE applies the activity multiplier', () {
      expect(athlete.tdee, closeTo(1792.5 * 1.55, 0.1));
    });

    test('goal shifts the calorie target', () {
      final cutting = athlete.copyWith(goal: FitnessGoal.loseFat);
      expect(cutting.calorieTarget, lessThan(athlete.calorieTarget));
      expect(athlete.calorieTarget - cutting.calorieTarget, 750);
    });

    test('macros are consistent with the calorie target', () {
      final kcalFromMacros =
          athlete.proteinTargetG * 4 + athlete.carbTargetG * 4 + athlete.fatTargetG * 9;
      expect(kcalFromMacros, closeTo(athlete.calorieTarget, 8));
    });

    test('measured body fat wins over the estimate', () {
      final measured = athlete.copyWith(bodyFatPct: 12);
      expect(measured.estimatedBodyFat, 12);
      expect(measured.leanMassKg, closeTo(70.4, 0.01));
    });
  });

  group('Workout maths', () {
    test('set volume and Epley 1RM', () {
      final set = SetLog(reps: 5, weightKg: 100, done: true);
      expect(set.volume, 500);
      expect(set.estimated1RM, closeTo(116.67, 0.01));
    });

    test('only completed sets count toward volume', () {
      final log = ExerciseLog(
        exerciseId: 'bench_press',
        sets: [
          SetLog(reps: 10, weightKg: 60, done: true),
          SetLog(reps: 10, weightKg: 60), // not ticked off
        ],
      );
      expect(log.volume, 600);
      expect(log.completedSets, 1);
    });

    test('session totals aggregate across exercises', () {
      final session = WorkoutSession(
        id: 's1',
        routineId: 'r1',
        title: 'Push',
        startedAt: DateTime(2026, 1, 1, 10),
        endedAt: DateTime(2026, 1, 1, 11),
        logs: [
          ExerciseLog(
            exerciseId: 'bench_press',
            sets: [
              SetLog(reps: 8, weightKg: 70, done: true),
              SetLog(reps: 8, weightKg: 70, done: true),
            ],
          ),
          ExerciseLog(exerciseId: 'ohp', sets: [SetLog(reps: 10, weightKg: 40, done: true)]),
        ],
      );
      expect(session.totalVolume, 1520);
      expect(session.totalSets, 3);
      expect(session.totalReps, 26);
      expect(session.duration.inMinutes, 60);
      expect(session.isFinished, isTrue);
    });

    test('routine estimates a sane session length', () {
      const routine = Routine(
        id: 'r',
        name: 'Push',
        exercises: [
          RoutineExercise(exerciseId: 'bench_press', sets: 4, restSec: 120),
          RoutineExercise(exerciseId: 'ohp', sets: 3, restSec: 90),
        ],
      );
      expect(routine.totalSets, 7);
      // 4*(40+120) + 3*(40+90) = 1030s -> 18 min
      expect(routine.estimatedMinutes, 18);
    });
  });

  group('CalorieMath', () {
    test('MET formula matches the compendium', () {
      // 6 MET at 80 kg -> 6*3.5*80/200 = 8.4 kcal/min
      expect(CalorieMath.kcalPerMinute(6, 80), closeTo(8.4, 0.001));
    });

    test('cardio burn uses logged minutes', () {
      final log = ExerciseLog(exerciseId: 'treadmill_run', sets: [], durationMin: 30);
      final kcal = CalorieMath.forExerciseLog(log, 80);
      expect(kcal, closeTo(9.8 * 3.5 * 80 / 200 * 30, 0.01));
    });

    test('resistance burn scales with completed sets, not wall clock', () {
      final oneSet = ExerciseLog(
        exerciseId: 'bench_press',
        sets: [SetLog(reps: 8, weightKg: 60, done: true)],
      );
      final twoSets = ExerciseLog(
        exerciseId: 'bench_press',
        sets: [
          SetLog(reps: 8, weightKg: 60, done: true),
          SetLog(reps: 8, weightKg: 60, done: true),
        ],
      );
      expect(
        CalorieMath.forExerciseLog(twoSets, 80),
        closeTo(CalorieMath.forExerciseLog(oneSet, 80) * 2, 0.001),
      );
    });

    test('unticked sets burn nothing', () {
      final log = ExerciseLog(exerciseId: 'bench_press', sets: [SetLog(reps: 8, weightKg: 60)]);
      expect(CalorieMath.forExerciseLog(log, 80), 0);
    });

    test('7700 kcal is about a kilogram of fat', () {
      expect(CalorieMath.kgFromKcal(7700), closeTo(1, 0.0001));
    });
  });

  group('Nutrition', () {
    test('entry macros scale from per-100 g values', () {
      final rice = FoodSeed.byId('rice_cooked')!;
      final entry = MealEntry.fromFood(rice, id: 'e1', slot: MealSlot.lunch, grams: 200);
      expect(entry.kcal, closeTo(rice.kcal * 2, 0.001));
      expect(entry.proteinG, closeTo(rice.proteinG * 2, 0.001));
    });

    test('day totals sum every slot', () {
      final roti = FoodSeed.byId('roti')!;
      final dal = FoodSeed.byId('dal')!;
      final day = DietDay(
        dayKey: '2026-01-01',
        entries: [
          MealEntry.fromFood(roti, id: '1', slot: MealSlot.lunch, grams: 80),
          MealEntry.fromFood(dal, id: '2', slot: MealSlot.lunch, grams: 200),
          MealEntry.fromFood(roti, id: '3', slot: MealSlot.dinner, grams: 40),
        ],
      );
      expect(day.forSlot(MealSlot.lunch).length, 2);
      expect(day.forSlot(MealSlot.breakfast), isEmpty);
      expect(day.kcal, closeTo(roti.kcal * 0.8 + dal.kcal * 2 + roti.kcal * 0.4, 0.01));
    });

    test('meal slot shares add up to the whole day', () {
      final total = MealSlot.values.fold(0.0, (s, m) => s + m.share);
      expect(total, closeTo(1.0, 0.0001));
    });
  });

  group('Avatar', () {
    test('leaner athletes get a better taper', () {
      final lean = AvatarSpec.fromProfile(athlete.copyWith(bodyFatPct: 10));
      final soft = AvatarSpec.fromProfile(athlete.copyWith(bodyFatPct: 32));
      expect(lean.waist, lessThan(soft.waist));
      expect(lean.taper, greaterThan(soft.taper));
    });

    test('tier is gated on lifetime volume', () {
      expect(AvatarSpec.fromProfile(athlete).tier, AvatarTier.rookie);
      expect(AvatarSpec.fromProfile(athlete, lifetimeVolumeKg: 150000).tier, AvatarTier.athlete);
      expect(AvatarSpec.fromProfile(athlete, lifetimeVolumeKg: 5000000).tier, AvatarTier.legend);
    });

    test('gear unlocks with tier and streak', () {
      final spec = AvatarSpec.fromProfile(athlete, lifetimeVolumeKg: 150000, streak: 10);
      expect(spec.hasBelt, isTrue);
      expect(spec.hasBand, isTrue);
      expect(AvatarSpec.fromProfile(athlete).hasBelt, isFalse);
    });

    test('lerp moves continuously between two bodies', () {
      final a = AvatarSpec.fromProfile(athlete.copyWith(bodyFatPct: 10));
      final b = AvatarSpec.fromProfile(athlete.copyWith(bodyFatPct: 30));
      final mid = a.lerpTo(b, 0.5);
      expect(mid.waist, closeTo((a.waist + b.waist) / 2, 0.0001));
      expect(a.lerpTo(b, 1).waist, closeTo(b.waist, 0.0001));
    });
  });

  group('Arena', () {
    Challenge room(List<ArenaMember> members) => Challenge(
      id: 'c',
      title: 'Test',
      metric: ChallengeMetric.volumeKg,
      startsAt: DateTime.now().subtract(const Duration(days: 1)),
      endsAt: DateTime.now().add(const Duration(days: 1)),
      members: members,
    );

    test('ranks descending and finds the user', () {
      final c = room(const [
        ArenaMember(id: 'me', name: 'You', score: 5000, isMe: true),
        ArenaMember(id: 'a', name: 'Arjun', score: 9000),
        ArenaMember(id: 'b', name: 'Dev', score: 1000),
      ]);
      expect(c.leaderboard.first.name, 'Arjun');
      expect(c.myRank, 2);
      expect(c.gapToLeader, 4000);
      expect(c.isLive, isTrue);
    });

    test('leader has no gap', () {
      final c = room(const [
        ArenaMember(id: 'me', name: 'You', score: 9000, isMe: true),
        ArenaMember(id: 'a', name: 'Arjun', score: 1000),
      ]);
      expect(c.myRank, 1);
      expect(c.gapToLeader, 0);
    });
  });

  group('Serialization round-trips', () {
    test('profile', () {
      final back = UserProfile.fromJson(athlete.toJson());
      expect(back.name, athlete.name);
      expect(back.calorieTarget, athlete.calorieTarget);
      expect(back.goal, athlete.goal);
    });

    test('session with nested logs', () {
      final session = WorkoutSession(
        id: 's',
        routineId: 'r',
        title: 'Pull',
        startedAt: DateTime(2026, 3, 2, 8),
        endedAt: DateTime(2026, 3, 2, 9),
        caloriesBurned: 412,
        logs: [
          ExerciseLog(
            exerciseId: 'deadlift',
            sets: [SetLog(reps: 5, weightKg: 140, done: true, rpe: 8)],
          ),
        ],
      );
      final back = WorkoutSession.fromJson(session.toJson());
      expect(back.totalVolume, session.totalVolume);
      expect(back.logs.single.sets.single.rpe, 8);
      expect(back.caloriesBurned, 412);
    });

    test('diet day', () {
      final day = DietDay(
        dayKey: '2026-02-02',
        waterMl: 1500,
        entries: [
          MealEntry.fromFood(FoodSeed.byId('whey')!, id: 'x', slot: MealSlot.snack, grams: 30),
        ],
      );
      final back = DietDay.fromJson(day.toJson());
      expect(back.waterMl, 1500);
      expect(back.kcal, closeTo(day.kcal, 0.001));
    });

    test('challenge', () {
      final c = Challenge(
        id: 'c1',
        title: 'Iron',
        metric: ChallengeMetric.calories,
        startsAt: DateTime(2026, 1, 1),
        endsAt: DateTime(2026, 1, 8),
        joinCode: 'ABC123',
        members: const [ArenaMember(id: 'me', name: 'You', score: 12, isMe: true)],
      );
      final back = Challenge.fromJson(c.toJson());
      expect(back.joinCode, 'ABC123');
      expect(back.metric, ChallengeMetric.calories);
      expect(back.members.single.isMe, isTrue);
    });
  });

  group('Formatting and dates', () {
    test('compact scales at the right thresholds', () {
      expect(Fmt.compact(999), '999');
      expect(Fmt.compact(12500), '12.5k');
      expect(Fmt.compact(2400000), '2.4M');
    });

    test('signed values carry an explicit sign', () {
      expect(Fmt.signed(2.4), '+2.4');
      expect(Fmt.signed(-2.4), '-2.4');
      expect(Fmt.signed(0), '0.0');
    });

    test('water switches to litres', () {
      expect(Fmt.water(750), '750 ml');
      expect(Fmt.water(2500), '2.5 L');
    });

    test('day keys are stable and sortable', () {
      expect(DateTime(2026, 3, 7).dayKey, '2026-03-07');
      expect(Dates.lastNDays(7).length, 7);
      expect(Dates.lastNDays(7).last.dayKey, Dates.today());
    });

    test('stopwatch formats mm:ss and hh:mm:ss', () {
      expect(Dates.stopwatch(const Duration(minutes: 4, seconds: 7)), '04:07');
      expect(Dates.stopwatch(const Duration(hours: 1, minutes: 2, seconds: 3)), '01:02:03');
    });
  });

  group('Seed data integrity', () {
    test('exercise ids are unique and MET values plausible', () {
      final ids = ExerciseSeed.all.map((e) => e.id).toSet();
      expect(ids.length, ExerciseSeed.all.length);
      for (final e in ExerciseSeed.all) {
        expect(e.met, greaterThan(1), reason: e.name);
        expect(e.met, lessThan(20), reason: e.name);
      }
    });

    test('food ids are unique and macros roughly match their calories', () {
      final ids = FoodSeed.all.map((f) => f.id).toSet();
      expect(ids.length, FoodSeed.all.length);
      for (final f in FoodSeed.all) {
        final derived = f.proteinG * 4 + f.carbsG * 4 + f.fatG * 9;
        expect((derived - f.kcal).abs(), lessThan(60), reason: f.name);
      }
    });

    test('every seeded routine references a real exercise', () {
      for (final e in ExerciseSeed.all) {
        expect(ExerciseSeed.byId(e.id), isNotNull);
      }
      expect(ExerciseSeed.byId('does_not_exist'), isNull);
    });

    test('food search matches name and category', () {
      final paneer = FoodSeed.search('paneer').map((f) => f.id).toList();
      expect(paneer.first, 'paneer'); // the plain food before dishes made with it
      expect(paneer, containsAll(['palak_paneer', 'paneer_butter_masala']));
      expect(FoodSeed.search('rice').first.id, isNot('veg_fried_rice'));
      expect(FoodSeed.search('Dairy').map((f) => f.id), contains('milk'));
      expect(FoodSeed.search(''), FoodSeed.all);
    });
  });
}
