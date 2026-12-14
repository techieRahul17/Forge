import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymdiet/core/providers/app_providers.dart';
import 'package:gymdiet/data/models/body_shape.dart';
import 'package:gymdiet/data/models/exercise_guide.dart';
import 'package:gymdiet/data/models/user_profile.dart';
import 'package:gymdiet/data/models/workout.dart';
import 'package:gymdiet/data/repositories/local_store.dart';
import 'package:gymdiet/data/seed/exercise_guide_seed.dart';
import 'package:gymdiet/features/body/providers/body_provider.dart';
import 'package:gymdiet/features/profile/providers/profile_provider.dart';
import 'package:gymdiet/features/progress/providers/progress_provider.dart';

BodyShape _body({
  Sex sex = Sex.male,
  double h = 175,
  double w = 75,
  double bf = 18,
  double? waist,
  Map<Muscle, double> trained = const {},
}) => BodyShape.estimate(
  sex: sex,
  heightCm: h,
  weightKg: w,
  bodyFatPct: bf,
  waistCm: waist,
  trained: trained,
);

WorkoutSession _session(String exercise, int sets, DateTime at) => WorkoutSession(
  id: '$at',
  routineId: '',
  title: '',
  startedAt: at,
  endedAt: at,
  logs: [
    ExerciseLog(
      exerciseId: exercise,
      sets: [for (var i = 0; i < sets; i++) SetLog(reps: 8, weightKg: 60, done: true)],
    ),
  ],
);

void main() {
  group('estimated body', () {
    test('average people get average measurements', () {
      final man = _body();
      expect(man.waist, inInclusiveRange(82, 90));
      expect(man.chest, closeTo(98, 2));
      expect(man.arm, closeTo(32, 1));
      expect(man.shoulders, inInclusiveRange(46, 52));
      final woman = _body(sex: Sex.female, h: 163, w: 62, bf: 27);
      expect(woman.waist, inInclusiveRange(68, 80));
      expect(woman.hips, closeTo(98, 2));
      expect(woman.hips / woman.waist, greaterThan(man.hips / man.waist));
    });

    test('more fat is a bigger waist, more muscle is bigger limbs', () {
      expect(_body(bf: 30).waist, greaterThan(_body(bf: 12).waist + 15));
      expect(_body(w: 90, bf: 12).arm, greaterThan(_body(w: 70, bf: 12).arm + 2));
      expect(_body(bf: 10).definition, greaterThan(_body(bf: 25).definition));
    });

    test('a tape measurement is used exactly', () {
      expect(_body(waist: 91.5).waist, 91.5);
    });

    test('every plausible body has plausible numbers', () {
      for (final sex in Sex.values) {
        for (var h = 130.0; h <= 220; h += 15) {
          for (var bmi = 14.0; bmi <= 55; bmi += 4) {
            for (var bf = 4.0; bf <= 58; bf += 9) {
              final b = _body(sex: sex, h: h, w: bmi * h * h / 10000, bf: bf);
              for (final v in [b.neck, b.shoulders, b.chest, b.waist, b.hips, b.arm, b.thigh]) {
                expect(v.isFinite && v > 8 && v < 260, isTrue, reason: '$sex $h $bmi $bf: $v');
              }
              expect(b.definition, inInclusiveRange(0, 1));
            }
          }
        }
      }
    });

    test('training fills a muscle out, but never by much', () {
      final grown = _body(trained: {Muscle.biceps: 1, Muscle.triceps: 1});
      expect(grown.arm, greaterThan(_body().arm));
      expect(grown.arm / _body().arm, lessThan(1.04));
    });
  });

  test('a workout marks its muscles, then they recover', () {
    final now = DateTime(2026, 5, 10, 18);
    MuscleState after(Duration d) => MuscleState.from(
      [_session('bench_press', 6, now.subtract(d))],
      ExerciseGuideSeed.byId,
      now: now,
    );
    expect(after(Duration.zero).fresh[Muscle.chest], 1);
    expect(after(const Duration(hours: 36)).fresh[Muscle.chest], closeTo(0.5, 0.01));
    expect(after(const Duration(hours: 73)).fresh[Muscle.chest], isNull);
    expect(after(const Duration(days: 10)).trained[Muscle.chest], greaterThan(0));
    expect(after(const Duration(days: 57)).trained, isEmpty);
    expect(after(Duration.zero).fresh[Muscle.quads], isNull);
  });

  test('a goal lower in weight is also lower in fat', () {
    final fat = projectedBodyFat(weightKg: 90, bodyFatPct: 28, targetKg: 80);
    expect(fat, closeTo((25.2 - 8) / 80 * 100, 0.01));
    expect(projectedBodyFat(weightKg: 60, bodyFatPct: 12, targetKg: 66), greaterThan(12));
  });

  group('stored', () {
    late ProviderContainer c;

    setUp(() async {
      final store = await LocalStore.initForTests();
      c = ProviderContainer(overrides: [localStoreProvider.overrideWithValue(store)]);
      await c
          .read(profileProvider.notifier)
          .create(
            name: 'Asha',
            sex: Sex.female,
            age: 30,
            heightCm: 165,
            weightKg: 70,
            goal: FitnessGoal.loseFat,
            activity: ActivityLevel.light,
            bodyFatPct: 32,
            targetWeightKg: 62,
          );
    });
    tearDown(() => c.dispose());

    test('the timeline runs from the first weigh-in to the goal', () async {
      final logs = c.read(bodyLogsProvider.notifier);
      final now = DateTime.now();
      await logs.record(weightKg: 74, bodyFatPct: 35, on: now.subtract(const Duration(days: 60)));
      await logs.record(weightKg: 70, bodyFatPct: 32, on: now);
      final t = c.read(bodyTimelineProvider);
      expect(t.length, 3);
      expect(t.first.weightKg, 74);
      expect(t[1].label, 'Today');
      expect(t.last.isGoal, isTrue);
      expect(t.first.spec.body.waist, greaterThan(t[1].spec.body.waist));
      expect(t[1].spec.body.waist, greaterThan(t.last.spec.body.waist));
    });

    test('weighing in twice in a day keeps the waist from the first', () async {
      final logs = c.read(bodyLogsProvider.notifier);
      await logs.record(weightKg: 70, waistCm: 81);
      await logs.record(weightKg: 69.8);
      expect(c.read(latestBodyLogProvider)!.waistCm, 81);
      expect(c.read(avatarSpecProvider)!.body.waist, 81);
    });

    test('an old tape measurement is dropped once the weight has moved', () async {
      final logs = c.read(bodyLogsProvider.notifier);
      await logs.record(
        weightKg: 78,
        waistCm: 99,
        on: DateTime.now().subtract(const Duration(days: 90)),
      );
      await logs.record(weightKg: 70);
      expect(c.read(avatarSpecProvider)!.body.waist, isNot(99));
    });

    test('photos are saved, capped and deleted', () async {
      final photos = c.read(bodyPhotosProvider.notifier);
      for (var i = 0; i < BodyPhotoNotifier.limit + 2; i++) {
        await photos.save(Uint8List.fromList([i]));
      }
      final all = c.read(bodyPhotosProvider);
      expect(all.length, BodyPhotoNotifier.limit);
      expect(photos.bytes(all.first.id), [0]);
      expect(c.read(latestPhotoProvider), [BodyPhotoNotifier.limit + 1]);
      await photos.remove(all.first.id);
      expect(photos.bytes(all.first.id), isNull);
    });
  });
}
