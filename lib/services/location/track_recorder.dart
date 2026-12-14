import 'dart:math' as math;

import '../../data/models/activity.dart';

/// Turns noisy GPS readings into a track with honest numbers.
///
/// Phones wander by several metres while standing still and sometimes jump
/// across a street. Adding every reading up would invent distance, so a fix
/// counts only once it is clearly somewhere new and could have been reached.
///
/// Time is asked for and never read from the system, so tests run instantly.
class TrackRecorder {
  TrackRecorder(
    this.type, {
    this.gps = true,
    List<TrackPoint> points = const [],
    double active = 0,
    double moving = 0,
    double distance = 0,
    this.climb = 0,
  }) : points = [...points],
       _active = active,
       _moving = moving,
       _distance = distance;

  final ActivityType type;

  /// False indoors, or when there is no permission: time only.
  final bool gps;
  final List<TrackPoint> points;

  /// Seconds recorded before the current stretch.
  double _active;
  double _moving;
  double _distance;
  double climb;

  DateTime? _since;
  GpsFix? _anchor;
  int _jumps = 0;
  double? _height;
  double? _low;

  /// A fix vaguer than this says too little to use.
  static const usable = 35.0;

  /// The smallest step that counts, in metres.
  static const _leastStep = 4.0;

  bool get recording => _since != null;
  double get distance => _distance;

  /// Seconds since the start, without the pauses the person asked for.
  double activeAt(DateTime now) => _active + (_since == null ? 0 : _seconds(_since!, now));

  /// Seconds actually moving. Between fixes it runs on for as long as the next
  /// step is bound to cover, so the clock never has to jump back.
  double movingAt(DateTime now) {
    if (!gps) return activeAt(now);
    final a = _anchor;
    if (a == null || _since == null) return _moving;
    return _moving + math.min(_seconds(a.at, now).clamp(0, double.infinity), _grace);
  }

  double get _grace => _leastStep / type.minSpeed;

  /// Standing at a light, or somewhere with no signal.
  bool stillAt(DateTime now) =>
      gps && recording && (_anchor == null || _seconds(_anchor!.at, now) > _grace + 2);

  static double _seconds(DateTime a, DateTime b) => b.difference(a).inMilliseconds / 1000;

  void start(DateTime now) {
    if (recording) return;
    _since = now;
    _anchor = null;
    _jumps = 0;
  }

  void pause(DateTime now) {
    if (!recording) return;
    _moving = movingAt(now);
    _active = activeAt(now);
    _since = null;
    _anchor = null;
  }

  /// True when [f] added a point.
  bool add(GpsFix f, {int? bpm}) {
    if (!gps || !recording || f.accuracy > usable) return false;
    final a = _anchor;
    if (a == null) {
      _place(f, bpm, starts: true);
      return true;
    }

    final took = _seconds(a.at, f.at);
    if (took <= 0) return false;
    final d = TrackMath.metres(a.lat, a.lng, f.lat, f.lng);

    if (d / took > type.maxSpeed) {
      // One wild reading is noise. Several in a row mean the old spot was
      // wrong, or the person took a lift, so carry on from here without
      // counting the gap.
      if (++_jumps < 5) return false;
      _moving = movingAt(f.at);
      _place(f, bpm, starts: true);
      return true;
    }
    _jumps = 0;

    if (d < (f.accuracy * 0.5).clamp(_leastStep, 12)) return false;
    // The satellites say it is not moving and the step is within the blur.
    final speed = f.speed;
    if (speed != null && speed < type.minSpeed * 0.5 && d < f.accuracy * 1.5) return false;

    _distance += d;
    _moving += math.min(took, d / type.minSpeed);
    _place(f, bpm, starts: false);
    return true;
  }

  void _place(GpsFix f, int? bpm, {required bool starts}) {
    _anchor = f;
    _jumps = 0;
    _rise(f.altitude, starts);
    points.add(
      TrackPoint(
        lat: f.lat,
        lng: f.lng,
        distance: _distance,
        moving: _moving,
        elapsed: activeAt(f.at),
        altitude: _height,
        bpm: bpm,
        starts: starts,
      ),
    );
  }

  /// GPS height is the least reliable number of all. It is smoothed, and a
  /// climb counts only once it is three metres above the last low.
  void _rise(double? altitude, bool starts) {
    if (altitude == null) return;
    final h = _height;
    if (h == null || starts) {
      _height = _low = altitude;
      return;
    }
    final now = _height = h + (altitude - h) * 0.2;
    if (now < _low!) {
      _low = now;
    } else if (now - _low! >= 3) {
      climb += now - _low!;
      _low = now;
    }
  }

  /// Speed over the last stretch of movement, metres a second. Zero when still.
  double speedAt(DateTime now) {
    if (stillAt(now) || points.length < 2) return 0;
    final last = points.last;
    for (var i = points.length - 2; i >= 0; i--) {
      final span = last.moving - points[i].moving;
      if (span >= 20 || i == 0 || points[i].starts) {
        return span <= 3 ? 0 : (last.distance - points[i].distance) / span;
      }
    }
    return 0;
  }
}
