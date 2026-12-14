import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymdiet/core/utils/calorie_math.dart';
import 'package:gymdiet/data/models/heart.dart';
import 'package:gymdiet/data/models/user_profile.dart';
import 'package:gymdiet/data/models/workout.dart';
import 'package:gymdiet/services/devices/health_store.dart';
import 'package:gymdiet/services/devices/heart_rate_source.dart';
import 'package:gymdiet/services/devices/heart_recorder.dart';

const _me = UserProfile(
  id: 'me',
  name: 'Asha',
  sex: Sex.female,
  age: 30,
  heightCm: 168,
  weightKg: 64,
  goal: FitnessGoal.buildMuscle,
  activity: ActivityLevel.moderate,
);

void main() {
  group('heart rate packets', () {
    int? read(List<int> b) => parseHeartRate(Uint8List.fromList(b));

    test('one-byte and two-byte rates', () {
      expect(read([0x00, 72]), 72);
      expect(read([0x01, 0xB4, 0x00]), 180);
      expect(read([0x10, 90, 0x20, 0x03]), 90); // beat intervals after the rate
    });

    test('a strap that is not worn reports nothing', () {
      expect(read([0x04, 80]), isNull);
      expect(read([0x06, 80]), 80);
    });

    test('broken or impossible readings are dropped', () {
      expect(read([]), isNull);
      expect(read([0x00]), isNull);
      expect(read([0x01, 80]), isNull);
      expect(read([0x00, 0]), isNull);
      expect(read([0x01, 0xFF, 0xFF]), isNull);
    });
  });

  group('recorder', () {
    final start = DateTime(2026, 3, 1, 8);

    test('averages over time, not over the number of readings', () {
      final r = HeartRecorder(_me);
      // Ten readings in ten seconds at 100, then one minute at 160.
      for (var i = 0; i <= 10; i++) {
        r.add(100, start.add(Duration(seconds: i)));
      }
      r
        ..add(160, start.add(const Duration(seconds: 11)))
        ..add(160, start.add(const Duration(seconds: 71)));
      final s = r.summary('Strap')!;
      expect(s.avg, inInclusiveRange(150, 152));
      expect(s.max, 160);
      expect(s.seconds, 71);
      expect(s.zoneSeconds.fold(0, (a, b) => a + b), closeTo(71, 2));
    });

    test('a long silence is a gap, not a steady heart', () {
      final r = HeartRecorder(_me)
        ..add(120, start)
        ..add(120, start.add(const Duration(seconds: 60)))
        ..add(120, start.add(const Duration(minutes: 20)))
        ..add(120, start.add(const Duration(minutes: 21)));
      expect(r.summary('')!.seconds, 120);
    });

    test('too little to say anything is null', () {
      final r = HeartRecorder(_me)
        ..add(120, start)
        ..add(120, start.add(const Duration(seconds: 30)));
      expect(r.summary(''), isNull);
    });

    test('measured calories win only when they cover the workout', () {
      WorkoutSession session(int seconds) => WorkoutSession(
        id: 's',
        routineId: '',
        title: '',
        startedAt: start,
        endedAt: start.add(const Duration(minutes: 30)),
        logs: [],
        heart: HeartSummary(avg: 140, max: 170, seconds: seconds, kcal: 250),
      );
      expect(CalorieMath.bestForSession(session(1500), _me), 250);
      expect(CalorieMath.bestForSession(session(300), _me), isNot(250));
    });

    test('summary survives being saved', () {
      const h = HeartSummary(
        avg: 140,
        max: 171,
        seconds: 900,
        zoneSeconds: [10, 20, 400, 400, 70],
        kcal: 120,
        source: 'Polar H10',
      );
      final back = HeartSummary.fromJson(h.toJson());
      expect(back.zoneSeconds, h.zoneSeconds);
      expect(back.source, 'Polar H10');
    });
  });

  test('zones meet without gaps or overlaps', () {
    final max = HeartMath.maxFor(30);
    for (final z in HeartZone.values) {
      final (lo, hi) = HeartMath.range(z, max);
      expect(HeartMath.zone(lo, max), z);
      expect(HeartMath.zone(hi, max), z);
      if (z != HeartZone.max) {
        expect(HeartMath.range(HeartZone.values[z.index + 1], max).$1, hi + 1);
      }
    }
  });

  test('overlapping sleep is counted once, on the morning it ended', () {
    final night = DateTime(2026, 3, 1, 23);
    final sleep = sleepByDay([
      (from: night, to: night.add(const Duration(hours: 8))),
      (from: night.add(const Duration(hours: 1)), to: night.add(const Duration(hours: 4))),
      // A nap the next afternoon.
      (from: DateTime(2026, 3, 2, 14), to: DateTime(2026, 3, 2, 14, 30)),
      // Nonsense from a watch with a wrong clock.
      (from: night, to: night.subtract(const Duration(hours: 1))),
    ]);
    expect(sleep, {'2026-03-02': 510});
  });

  test('sleep split across midnight stays one night', () {
    final sleep = sleepByDay([
      (from: DateTime(2026, 3, 1, 22), to: DateTime(2026, 3, 1, 23, 30)),
      (from: DateTime(2026, 3, 1, 23, 45), to: DateTime(2026, 3, 2, 6)),
    ]);
    expect(sleep, {'2026-03-02': 90 + 375});
  });
}
