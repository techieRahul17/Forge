import 'dart:math' as math;

import '../../core/utils/calorie_math.dart';
import '../../data/models/heart.dart';
import '../../data/models/user_profile.dart';

/// Adds up heart-rate readings over a workout.
class HeartRecorder {
  HeartRecorder(this.profile) : maxBpm = HeartMath.maxFor(profile.age);

  final UserProfile profile;
  final int maxBpm;

  /// A strap reports every second and a watch can go minutes between
  /// readings. Beyond this long, the gap is a gap and not a steady heart.
  static const _longestStep = Duration(minutes: 2);

  DateTime? _at;
  int _bpm = 0;
  int _peak = 0;
  double _seconds = 0;
  double _beats = 0;
  double _kcal = 0;
  final _zones = List<double>.filled(5, 0);

  bool get isEmpty => _seconds == 0;

  void add(int bpm, DateTime at) {
    final from = _at;
    if (from != null && !at.isAfter(from)) return;
    final step = from == null ? Duration.zero : at.difference(from);
    if (step > Duration.zero && step <= _longestStep) {
      final s = step.inMilliseconds / 1000;
      final mean = (_bpm + bpm) / 2;
      _seconds += s;
      _beats += mean * s;
      _zones[HeartMath.zone(mean.round(), maxBpm).index] += s;
      _kcal +=
          (CalorieMath.kcalPerMinuteFromHeart(mean.round(), profile) ??
              CalorieMath.kcalPerMinute(1.6, profile.weightKg)) *
          s /
          60;
    }
    _at = at;
    _bpm = bpm;
    _peak = math.max(_peak, bpm);
  }

  /// Loses the thread without losing the totals, for a pause or a dropped link.
  void breakHere() => _at = null;

  /// Null with under a minute of readings: too little to say anything.
  HeartSummary? summary(String source) => _seconds < 60
      ? null
      : HeartSummary(
          avg: (_beats / _seconds).round(),
          max: _peak,
          seconds: _seconds.round(),
          zoneSeconds: [for (final z in _zones) z.round()],
          kcal: _kcal,
          source: source,
        );
}
