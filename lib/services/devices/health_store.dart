import 'package:flutter/foundation.dart';
import 'package:health/health.dart';

import '../../core/utils/date_x.dart';
import '../../data/models/activity.dart';
import '../../data/models/health_day.dart';
import '../../data/models/workout.dart';

enum HealthAccess { granted, denied, needsInstall }

typedef HeartPoint = ({DateTime at, int bpm});
typedef Span = ({DateTime from, DateTime to});

/// The phone's shared health records. Garmin, Fitbit, Samsung, Apple Watch,
/// Wear OS, Mi Band and Oura all write here, so one connection covers them.
abstract interface class HealthStore {
  bool get supported;
  String get name;

  Future<HealthAccess> connect();
  Future<void> openInstall();

  /// The last [count] days, oldest first.
  Future<List<HealthDay>> days(int count);
  Future<List<HeartPoint>> heartRate(DateTime from, DateTime to);
  Future<bool> saveWorkout(WorkoutSession session);
}

class PhoneHealthStore implements HealthStore {
  PhoneHealthStore();

  final _health = Health();
  bool _configured = false;

  static bool get _ios => defaultTargetPlatform == TargetPlatform.iOS;

  @override
  bool get supported => !kIsWeb && (_ios || defaultTargetPlatform == TargetPlatform.android);

  @override
  String get name => _ios ? 'Apple Health' : 'Health Connect';

  /// iOS files sleep by stage; Android keeps one record for the night.
  static final _sleep = _ios
      ? const [
          HealthDataType.SLEEP_ASLEEP,
          HealthDataType.SLEEP_LIGHT,
          HealthDataType.SLEEP_DEEP,
          HealthDataType.SLEEP_REM,
        ]
      : const [HealthDataType.SLEEP_SESSION];

  static final _access = <HealthDataType, HealthDataAccess>{
    HealthDataType.STEPS: HealthDataAccess.READ,
    HealthDataType.HEART_RATE: HealthDataAccess.READ,
    HealthDataType.RESTING_HEART_RATE: HealthDataAccess.READ,
    for (final t in _sleep) t: HealthDataAccess.READ,
    HealthDataType.WORKOUT: HealthDataAccess.WRITE,
    if (_ios) ...{
      HealthDataType.DISTANCE_WALKING_RUNNING: HealthDataAccess.WRITE,
      HealthDataType.DISTANCE_CYCLING: HealthDataAccess.WRITE,
    } else
      HealthDataType.DISTANCE_DELTA: HealthDataAccess.WRITE,
    _ios ? HealthDataType.ACTIVE_ENERGY_BURNED : HealthDataType.TOTAL_CALORIES_BURNED:
        HealthDataAccess.WRITE,
  };

  Future<void> _setUp() async {
    if (_configured) return;
    await _health.configure();
    _configured = true;
  }

  @override
  Future<HealthAccess> connect() async {
    await _setUp();
    if (!_ios && !await _health.isHealthConnectAvailable()) return HealthAccess.needsInstall;
    final ok = await _health.requestAuthorization(
      _access.keys.toList(),
      permissions: _access.values.toList(),
    );
    return ok ? HealthAccess.granted : HealthAccess.denied;
  }

  @override
  Future<void> openInstall() => _health.installHealthConnect();

  @override
  Future<List<HealthDay>> days(int count) async {
    await _setUp();
    final dates = Dates.lastNDays(count);
    final now = DateTime.now();

    // Each kind on its own: refusing one permission must not hide the rest.
    Future<List<HealthDataPoint>> read(List<HealthDataType> types, DateTime from) async {
      try {
        return await _health.getHealthDataFromTypes(types: types, startTime: from, endTime: now);
      } catch (e) {
        debugPrint('Health read skipped: $e');
        return const [];
      }
    }

    final sleep = sleepByDay([
      for (final p in await read(_sleep, dates.first.subtract(const Duration(hours: 12))))
        (from: p.dateFrom, to: p.dateTo),
    ]);
    final resting = <String, int>{
      for (final p in await read(const [HealthDataType.RESTING_HEART_RATE], dates.first))
        if (p.value case final NumericHealthValue v) p.dateTo.dayKey: v.numericValue.round(),
    };

    final out = <HealthDay>[];
    for (final d in dates) {
      final end = DateTime(d.year, d.month, d.day + 1);
      int? steps;
      try {
        steps = await _health.getTotalStepsInInterval(d, end.isAfter(now) ? now : end);
      } catch (e) {
        debugPrint('Steps skipped: $e');
      }
      out.add(
        HealthDay(
          dayKey: d.dayKey,
          steps: steps,
          sleepMinutes: sleep[d.dayKey],
          restingBpm: resting[d.dayKey],
        ),
      );
    }
    return out;
  }

  @override
  Future<List<HeartPoint>> heartRate(DateTime from, DateTime to) async {
    await _setUp();
    final points = await _health.getHealthDataFromTypes(
      types: const [HealthDataType.HEART_RATE],
      startTime: from,
      endTime: to,
    );
    return [
      for (final p in points)
        if (p.value case final NumericHealthValue v) (at: p.dateFrom, bpm: v.numericValue.round()),
    ]..sort((a, b) => a.at.compareTo(b.at));
  }

  static HealthWorkoutActivityType _outing(ActivityType t) => switch (t) {
    ActivityType.run => HealthWorkoutActivityType.RUNNING,
    ActivityType.walk => HealthWorkoutActivityType.WALKING,
    ActivityType.hike => HealthWorkoutActivityType.HIKING,
    ActivityType.ride => HealthWorkoutActivityType.BIKING,
    ActivityType.indoorRun =>
      _ios ? HealthWorkoutActivityType.RUNNING : HealthWorkoutActivityType.RUNNING_TREADMILL,
    ActivityType.indoorRide =>
      _ios ? HealthWorkoutActivityType.BIKING : HealthWorkoutActivityType.BIKING_STATIONARY,
  };

  @override
  Future<bool> saveWorkout(WorkoutSession session) async {
    final end = session.endedAt;
    if (end == null || !end.isAfter(session.startedAt)) return false;
    await _setUp();
    if (session.activity case final a?) {
      Future<bool> save(int? metres) => _health.writeWorkoutData(
        activityType: _outing(a.type),
        start: session.startedAt,
        end: end,
        totalEnergyBurned: session.caloriesBurned.round(),
        totalDistance: metres,
        title: session.title,
      );
      if (a.distanceM < 10) return save(null);
      // People who connected before distance was shared never gave permission
      // for it. The workout is still worth saving without.
      try {
        if (await save(a.distanceM.round())) return true;
      } catch (e) {
        debugPrint('Distance not shared: $e');
      }
      return save(null);
    }
    final type = session.circuit
        ? HealthWorkoutActivityType.HIGH_INTENSITY_INTERVAL_TRAINING
        : _ios
        ? HealthWorkoutActivityType.TRADITIONAL_STRENGTH_TRAINING
        : HealthWorkoutActivityType.STRENGTH_TRAINING;
    return _health.writeWorkoutData(
      activityType: type,
      start: session.startedAt,
      end: end,
      totalEnergyBurned: session.caloriesBurned.round(),
      title: session.title,
    );
  }
}

/// Minutes asleep per day, filed under the day the person woke up.
///
/// A watch and a phone often both record the same night, and stages overlap
/// the whole, so spans are merged before they are counted.
Map<String, int> sleepByDay(List<Span> spans) {
  final sorted = [
    for (final s in spans)
      if (s.to.isAfter(s.from)) s,
  ]..sort((a, b) => a.from.compareTo(b.from));
  final merged = <Span>[];
  for (final s in sorted) {
    if (merged.isNotEmpty && !s.from.isAfter(merged.last.to)) {
      final last = merged.removeLast();
      merged.add((from: last.from, to: s.to.isAfter(last.to) ? s.to : last.to));
    } else {
      merged.add(s);
    }
  }
  final out = <String, int>{};
  for (final s in merged) {
    // Falling asleep before midnight still belongs to the next morning.
    final woke = s.to.hour >= 20 ? DateTime(s.to.year, s.to.month, s.to.day + 1) : s.to;
    out.update(
      woke.dayKey,
      (v) => v + s.to.difference(s.from).inMinutes,
      ifAbsent: () => s.to.difference(s.from).inMinutes,
    );
  }
  return out;
}
