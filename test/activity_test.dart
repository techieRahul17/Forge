import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymdiet/core/providers/app_providers.dart';
import 'package:gymdiet/core/utils/formatters.dart';
import 'package:gymdiet/data/models/activity.dart';
import 'package:gymdiet/data/models/body_shape.dart';
import 'package:gymdiet/data/models/exercise_guide.dart';
import 'package:gymdiet/data/models/workout.dart';
import 'package:gymdiet/data/repositories/local_store.dart';
import 'package:gymdiet/data/seed/exercise_guide_seed.dart';
import 'package:gymdiet/data/seed/exercise_seed.dart';
import 'package:gymdiet/features/activity/providers/activity_provider.dart';
import 'package:gymdiet/features/workout/providers/workout_provider.dart';
import 'package:gymdiet/services/location/location_source.dart';
import 'package:gymdiet/services/location/track_recorder.dart';

final _t0 = DateTime(2026, 12, 14, 7);
const _lat0 = 51.5, _lng0 = -0.12;

DateTime _at(num s) => _t0.add(Duration(milliseconds: (s * 1000).round()));

/// A fix [north] and [east] metres from the start.
GpsFix _fix(num s, double north, {double east = 0, double acc = 5, double? alt, double? speed}) =>
    GpsFix(
      lat: _lat0 + north / 111194.93,
      lng: _lng0 + east / (111194.93 * math.cos(_lat0 * math.pi / 180)),
      at: _at(s),
      accuracy: acc,
      altitude: alt,
      speed: speed,
    );

TrackRecorder _straight(double metres, double speed, {ActivityType type = ActivityType.run}) {
  final r = TrackRecorder(type)..start(_t0);
  for (var s = 0; s * speed <= metres + speed; s++) {
    r.add(_fix(s, s * speed));
  }
  return r;
}

class _FakeGps implements LocationSource {
  final out = StreamController<GpsFix>.broadcast(sync: true);
  LocationAccess access = LocationAccess.ready;

  @override
  Stream<GpsFix> listen({required String title}) => out.stream;
  @override
  Future<void> openSettings(LocationAccess access) async {}
  @override
  Future<LocationAccess> request() async => access;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('recorder', () {
    test('a steady run measures true', () {
      final r = _straight(1000, 3);
      expect(r.distance, closeTo(1000, 12));
      expect(r.movingAt(_at(334)), closeTo(334, 3));
      expect(r.speedAt(_at(334)), closeTo(3, 0.1));
    });

    test('standing still adds nothing, however the signal wanders', () {
      final r = TrackRecorder(ActivityType.run)..start(_t0);
      final rng = math.Random(4);
      for (var s = 0; s < 600; s++) {
        r.add(
          _fix(s, rng.nextDouble() * 5 - 2.5, east: rng.nextDouble() * 5 - 2.5, acc: 12, speed: 0),
        );
      }
      expect(r.distance, lessThan(15));
      expect(r.stillAt(_at(600)), isTrue);
      expect(r.speedAt(_at(600)), 0);
      expect(r.movingAt(_at(600)), lessThan(40));
    });

    test('one wild reading is ignored', () {
      final r = TrackRecorder(ActivityType.run)..start(_t0);
      for (var s = 0; s <= 100; s++) {
        r.add(s == 50 ? _fix(s, 900) : _fix(s, s * 3.0));
      }
      expect(r.distance, closeTo(300, 6));
    });

    test('a real jump is not counted as distance', () {
      final r = TrackRecorder(ActivityType.run)..start(_t0);
      for (var s = 0; s <= 60; s++) {
        r.add(_fix(s, s * 3.0));
      }
      for (var s = 61; s <= 120; s++) {
        r.add(_fix(s, 5000 + s * 3.0));
      }
      expect(r.distance, lessThan(380));
      expect(r.points.where((p) => p.starts), hasLength(2));
    });

    test('a tunnel is bridged when the signal returns', () {
      final r = TrackRecorder(ActivityType.run)..start(_t0);
      for (var s = 0; s <= 200; s++) {
        if (s > 60 && s < 120) continue;
        r.add(_fix(s, s * 3.0));
      }
      expect(r.distance, closeTo(600, 8));
      expect(r.movingAt(_at(200)), closeTo(200, 4));
    });

    test('vague fixes are not used', () {
      final r = TrackRecorder(ActivityType.walk)..start(_t0);
      expect(r.add(_fix(0, 0, acc: 80)), isFalse);
      expect(r.points, isEmpty);
    });

    test('a pause leaves out the time and the distance', () {
      final r = TrackRecorder(ActivityType.run)..start(_t0);
      for (var s = 0; s <= 100; s++) {
        r.add(_fix(s, s * 3.0));
      }
      r.pause(_at(100));
      expect(r.add(_fix(150, 400)), isFalse);
      r.start(_at(400));
      for (var s = 400; s <= 500; s++) {
        r.add(_fix(s, 600 + (s - 400) * 3.0));
      }
      expect(r.distance, closeTo(600, 10));
      expect(r.activeAt(_at(500)), closeTo(200, 0.1));
      expect(r.movingAt(_at(500)), closeTo(200, 5));
    });

    test('the moving clock never runs backwards', () {
      final rng = math.Random(9);
      final r = TrackRecorder(ActivityType.run)..start(_t0);
      var north = 0.0, last = 0.0;
      for (var s = 0; s < 900; s++) {
        if (s ~/ 60 % 3 != 1) north += rng.nextDouble() * 5;
        final wild = rng.nextInt(40) == 0 || (s > 500 && s < 510);
        r.add(_fix(s, wild ? north + 3000 : north, acc: 4 + rng.nextDouble() * 20));
        for (final half in [0.0, 0.5]) {
          final now = r.movingAt(_at(s + half));
          expect(now, greaterThanOrEqualTo(last - 1e-6), reason: 'at $s');
          last = now;
        }
      }
      expect(last, lessThanOrEqualTo(900));
    });

    test('climb ignores noise and counts a hill', () {
      final rng = math.Random(2);
      final flat = TrackRecorder(ActivityType.run)..start(_t0);
      final hill = TrackRecorder(ActivityType.run)..start(_t0);
      for (var s = 0; s < 600; s++) {
        final noise = rng.nextDouble() * 4 - 2;
        flat.add(_fix(s, s * 5.0, alt: 20 + noise));
        hill.add(_fix(s, s * 5.0, alt: 20 + s / 10 + noise));
      }
      expect(flat.climb, lessThan(6));
      expect(hill.climb, closeTo(60, 8));
    });

    test('indoors only the clock counts', () {
      final r = TrackRecorder(ActivityType.indoorRun, gps: false)..start(_t0);
      expect(r.movingAt(_at(90)), 90);
      expect(r.stillAt(_at(90)), isFalse);
    });
  });

  group('sums', () {
    test('splits add up and keep the last scrap', () {
      final s = TrackMath.splits(_straight(2500, 2.5).points);
      expect(s, hasLength(3));
      expect(s[0].seconds, closeTo(400, 2));
      expect(s[1].seconds, closeTo(400, 2));
      expect(s[2].metres, closeTo(500, 15));
      expect(s[0].full, isTrue);
      expect(s[2].full, isFalse);
    });

    test('the best kilometre is found in the middle', () {
      final p = <TrackPoint>[];
      var d = 0.0;
      for (var t = 0; t <= 1200; t += 10) {
        p.add(TrackPoint(lat: 0, lng: 0, distance: d, moving: t * 1.0, elapsed: t * 1.0));
        d += (t >= 400 && t < 700 ? 5 : 2.5) * 10;
      }
      expect(TrackMath.best(p, 1000), closeTo(200, 1));
      expect(TrackMath.best(p, 50000), isNull);
      expect(TrackMath.best(const [], 1000), isNull);
    });

    test('kcal is in the range textbooks give', () {
      double burn(ActivityType t, double kmh, {double climb = 0}) =>
          TrackMath.kcal(type: t, metres: kmh * 1000, seconds: 3600, weightKg: 70, climb: climb);
      expect(burn(ActivityType.run, 10), closeTo(773, 5));
      expect(burn(ActivityType.walk, 5), closeTo(248, 5));
      expect(burn(ActivityType.ride, 22), inInclusiveRange(550, 800));
      expect(burn(ActivityType.hike, 4, climb: 400), greaterThan(burn(ActivityType.hike, 4)));
      expect(TrackMath.kcal(type: ActivityType.run, metres: 0, seconds: 0, weightKg: 70), 0);
    });

    test('a saved track comes back the same', () {
      final p = _straight(3000, 4).points;
      final back = TrackCodec.decode(TrackCodec.encode(p));
      expect(back, hasLength(p.length));
      expect(back.last.distance, closeTo(p.last.distance, 0.1));
      expect(back.last.lat, closeTo(p.last.lat, 1e-5));
      expect(back.first.starts, isTrue);
      expect(back[5].starts, isFalse);
      expect(back[5].altitude, isNull);
      expect(TrackCodec.decode(null), isEmpty);
    });

    test('thinning keeps the ends and the breaks', () {
      final p = [
        for (var i = 0; i < 5000; i++)
          TrackPoint(
            lat: 0,
            lng: i * 1e-5,
            distance: i * 1.0,
            moving: i * 1.0,
            elapsed: i * 1.0,
            starts: i == 0 || i == 2501,
          ),
      ];
      final t = TrackMath.thin(p, most: 100);
      expect(t.length, inInclusiveRange(100, 104));
      expect(t.first.distance, 0);
      expect(t.last.distance, 4999);
      expect(t.map((q) => q.distance), containsAll([2500.0, 2501.0]));
    });

    test('the outline fits its box', () {
      final o = TrackMath.outline(_straight(1000, 3).points);
      expect(o.length, greaterThan(20));
      expect(o.where((v) => v < -1 || v > 1.0001), isEmpty);
      expect(TrackMath.outline(const []), isEmpty);
    });

    test('pace and clock read like a watch', () {
      expect(Fmt.pace(342), '5:42');
      expect(Fmt.pace(359.7), '6:00');
      expect(Fmt.pace(0), '-:--');
      expect(Fmt.pace(double.infinity), '-:--');
      expect(Fmt.clock(59), '0:59');
      expect(Fmt.clock(3727), '1:02:07');
      expect(Fmt.km(5234), '5.23');
    });
  });

  group('records', () {
    WorkoutSession run(int day, double metres, Map<int, int> bests) => WorkoutSession(
      id: '$day',
      routineId: '',
      title: 'Run',
      startedAt: DateTime(2026, 12, day),
      endedAt: DateTime(2026, 12, day, 1),
      logs: [],
      activity: ActivitySummary(
        type: ActivityType.run,
        distanceM: metres,
        movingSec: 1800,
        bests: bests,
      ),
    );

    test('only beating something counts', () {
      final a = run(1, 5000, {1000: 300, 5000: 1600});
      final b = run(2, 4000, {1000: 290});
      final c = run(3, 4500, {1000: 295});
      final all = [c, b, a];
      expect(recordsBrokenBy(a, all), isEmpty);
      expect(recordsBrokenBy(b, all).map((r) => r.label), ['Fastest 1 km']);
      expect(recordsBrokenBy(c, all), isEmpty);
      expect(activityRecords(all).map((r) => r.value), ['4:50', '26:40', '5.00 km']);
    });
  });

  test('every type points at a real move, so cardio reaches the muscle map', () {
    for (final t in ActivityType.values) {
      expect(ExerciseSeed.byId(t.exerciseId), isNotNull);
    }
    final s = WorkoutSession(
      id: 'r',
      routineId: '',
      title: 'Run',
      startedAt: _t0,
      endedAt: _at(3600),
      logs: [ExerciseLog(exerciseId: 'treadmill_run', sets: [], durationMin: 60)],
    );
    final m = MuscleState.from([s], ExerciseGuideSeed.byId, now: _at(3700));
    final worked = ExerciseGuideSeed.byId('treadmill_run')!.primary;
    expect(m.fresh[worked.first], greaterThan(0.5), reason: worked.first.label);
  });

  group('tracker', () {
    late LocalStore store;
    late _FakeGps gps;
    late DateTime now;

    ProviderContainer open() {
      final c = ProviderContainer(
        overrides: [
          localStoreProvider.overrideWithValue(store),
          locationSourceProvider.overrideWithValue(gps),
          nowProvider.overrideWithValue(() => now),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    setUp(() async {
      store = await LocalStore.initForTests();
      await store.putBool(LocalStore.kVoiceMuted, true);
      gps = _FakeGps();
      now = _t0;
    });

    void walk(int from, int to, double speed) {
      for (var s = from; s <= to; s++) {
        now = _at(s);
        gps.out.add(_fix(s, s * speed));
      }
    }

    test('a whole run, from finding you to history', () async {
      final c = open();
      final t = c.read(activityTrackerProvider.notifier);
      LiveActivity? live() => c.read(activityTrackerProvider);

      await t.prepare(ActivityType.run, const ActivityGoal.distance(1000));
      expect(live()!.phase, ActivityPhase.ready);
      expect(live()!.signal, GpsSignal.searching);
      gps.out.add(_fix(0, 0));
      expect(live()!.signal, GpsSignal.good);
      expect(live()!.points, isEmpty);

      await t.begin();
      walk(1, 400, 3);
      expect(live()!.distanceM, closeTo(1200, 15));
      expect(live()!.goalProgress, greaterThan(1));
      t.pause();
      expect(live()!.phase, ActivityPhase.paused);

      final s = await t.finish();
      expect(live(), isNull);
      expect(s!.title, 'Morning run');
      expect(s.activity!.distanceM, closeTo(1200, 15));
      expect(s.activity!.bests[1000], closeTo(333, 5));
      expect(s.caloriesBurned, greaterThan(60));
      expect(c.read(sessionsProvider).single.activity!.hasRoute, isTrue);
      expect(c.read(lifetimeStatsProvider).totalWorkouts, 1);
      expect(c.read(trackProvider(s.id)).length, greaterThan(100));
      expect(store.keysWith(LocalStore.kLivePoints), isEmpty);
      expect(store.getMap(LocalStore.kLiveActivity), isNull);
    });

    test('a crash mid-run comes back paused and carries on', () async {
      final first = open();
      final t = first.read(activityTrackerProvider.notifier);
      await t.prepare(ActivityType.run, const ActivityGoal.open());
      await t.begin();
      walk(1, 900, 3);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      first.dispose();

      now = _at(2000);
      final c = open();
      final live = c.read(activityTrackerProvider)!;
      expect(live.phase, ActivityPhase.paused);
      expect(live.distanceM, closeTo(2700, 60));
      expect(live.points.length, greaterThan(400));

      await c.read(activityTrackerProvider.notifier).resume();
      walk(2000, 2100, 3);
      final s = await c.read(activityTrackerProvider.notifier).finish();
      expect(s!.activity!.distanceM, closeTo(3000, 70));
      expect(s.activity!.movingSec, closeTo(1000, 40));
    });

    test('a treadmill takes its distance at the end', () async {
      final c = open();
      final t = c.read(activityTrackerProvider.notifier);
      await t.prepare(ActivityType.indoorRun, const ActivityGoal.time(600));
      await t.begin();
      now = _at(1200);
      t.pause();
      final s = await t.finish(distanceM: 4000);
      expect(s!.title, 'Morning treadmill run');
      expect(s.activity!.movingSec, 1200);
      expect(s.activity!.secondsPerKm, 300);
      expect(s.activity!.hasRoute, isFalse);
    });

    test('no permission still lets you record time', () async {
      gps.access = LocationAccess.blocked;
      final c = open();
      final t = c.read(activityTrackerProvider.notifier);
      await t.prepare(ActivityType.walk, const ActivityGoal.open());
      expect(c.read(activityTrackerProvider)!.access, LocationAccess.blocked);
      await t.begin(withoutGps: true);
      expect(c.read(activityTrackerProvider)!.gps, isFalse);
      expect(c.read(activityTrackerProvider)!.phase, ActivityPhase.recording);
      await t.discard();
      expect(c.read(activityTrackerProvider), isNull);
      expect(store.getMap(LocalStore.kLiveActivity), isNull);
    });

    test('backing out before the start leaves nothing behind', () async {
      final c = open();
      final t = c.read(activityTrackerProvider.notifier);
      await t.prepare(ActivityType.ride, const ActivityGoal.open());
      expect(gps.out.hasListener, isTrue);
      await t.leave();
      expect(gps.out.hasListener, isFalse);
      expect(c.read(activityTrackerProvider), isNull);
    });
  });
}
