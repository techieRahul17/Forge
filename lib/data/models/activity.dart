import 'dart:math' as math;

/// What can be tracked with distance instead of sets.
enum ActivityType { run, walk, hike, ride, indoorRun, indoorRide }

extension ActivityTypeX on ActivityType {
  String get label => switch (this) {
    ActivityType.run => 'Run',
    ActivityType.walk => 'Walk',
    ActivityType.hike => 'Hike',
    ActivityType.ride => 'Ride',
    ActivityType.indoorRun => 'Treadmill',
    ActivityType.indoorRide => 'Indoor ride',
  };

  /// "Morning run", "Evening treadmill run".
  String get noun => switch (this) {
    ActivityType.indoorRun => 'treadmill run',
    _ => label.toLowerCase(),
  };

  bool get outdoor => this != ActivityType.indoorRun && this != ActivityType.indoorRide;
  bool get onWheels => this == ActivityType.ride || this == ActivityType.indoorRide;
  bool get running => this == ActivityType.run || this == ActivityType.indoorRun;

  /// Faster than this between two fixes is a GPS error. Metres per second.
  double get maxSpeed => switch (this) {
    ActivityType.ride || ActivityType.indoorRide => 28,
    ActivityType.run || ActivityType.indoorRun => 11,
    _ => 6,
  };

  /// Slower than this counts as standing still. Metres per second.
  double get minSpeed => onWheels
      ? 1.0
      : running
      ? 0.7
      : 0.4;

  /// The library move that stands for this one, so the coach, the muscle map
  /// and the avatar count it like any other cardio.
  String get exerciseId => onWheels
      ? 'cycling'
      : running
      ? 'treadmill_run'
      : 'incline_walk';
}

enum GoalKind { open, distance, time }

/// What to aim for: nothing, metres, or seconds.
class ActivityGoal {
  const ActivityGoal.open() : kind = GoalKind.open, amount = 0;
  const ActivityGoal.distance(this.amount) : kind = GoalKind.distance;
  const ActivityGoal.time(this.amount) : kind = GoalKind.time;

  final GoalKind kind;
  final int amount;

  bool get isOpen => kind == GoalKind.open;

  double progress({required double distanceM, required double seconds}) => switch (kind) {
    GoalKind.open => 0,
    GoalKind.distance => distanceM / amount,
    GoalKind.time => seconds / amount,
  };

  String get label => switch (kind) {
    GoalKind.open => 'No goal',
    GoalKind.distance => '${_trim(amount / 1000)} km',
    GoalKind.time => '${amount ~/ 60} min',
  };

  static String _trim(double v) => v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);

  Map<String, dynamic> toJson() => {'kind': kind.name, 'amount': amount};

  factory ActivityGoal.fromJson(Map<dynamic, dynamic>? j) {
    final amount = (j?['amount'] as num?)?.toInt() ?? 0;
    if (amount <= 0) return const ActivityGoal.open();
    return switch (j?['kind']) {
      'distance' => ActivityGoal.distance(amount),
      'time' => ActivityGoal.time(amount),
      _ => const ActivityGoal.open(),
    };
  }

  @override
  bool operator ==(Object other) =>
      other is ActivityGoal && other.kind == kind && other.amount == amount;

  @override
  int get hashCode => Object.hash(kind, amount);
}

/// One raw reading from the phone.
class GpsFix {
  const GpsFix({
    required this.lat,
    required this.lng,
    required this.at,
    this.accuracy = 5,
    this.altitude,
    this.speed,
  });

  final double lat;
  final double lng;
  final DateTime at;

  /// Radius in metres the phone is fairly sure of.
  final double accuracy;
  final double? altitude;

  /// From the satellites themselves, when the phone reports it. Metres a second.
  final double? speed;
}

/// A fix that counted, with the running totals when it did.
class TrackPoint {
  const TrackPoint({
    required this.lat,
    required this.lng,
    required this.distance,
    required this.moving,
    required this.elapsed,
    this.altitude,
    this.bpm,
    this.starts = false,
  });

  final double lat;
  final double lng;

  /// Metres since the start.
  final double distance;

  /// Seconds moving, and seconds on the clock, since the start.
  final double moving;
  final double elapsed;
  final double? altitude;
  final int? bpm;

  /// First point after a start, a pause or a lost signal. No line leads to it.
  final bool starts;
}

/// One kilometre, or what was left at the end.
class KmSplit {
  const KmSplit({required this.metres, required this.seconds, this.climb = 0});

  final double metres;
  final double seconds;
  final double climb;

  double get secondsPerKm => metres <= 0 ? 0 : seconds / metres * 1000;
  bool get full => metres >= 999;

  List<num> toJson() => [metres.round(), seconds.round(), climb.round()];

  factory KmSplit.fromJson(List<dynamic> j) => KmSplit(
    metres: (j[0] as num).toDouble(),
    seconds: (j[1] as num).toDouble(),
    climb: (j[2] as num).toDouble(),
  );
}

/// Everything about a finished activity except the track itself, which is big
/// and stored on its own.
class ActivitySummary {
  const ActivitySummary({
    required this.type,
    required this.distanceM,
    required this.movingSec,
    this.climbM = 0,
    this.splits = const [],
    this.bests = const {},
    this.outline = const [],
    this.kcal = 0,
    this.goal = const ActivityGoal.open(),
  });

  final ActivityType type;
  final double distanceM;
  final int movingSec;
  final double climbM;
  final List<KmSplit> splits;

  /// Fastest time in seconds over each distance in [TrackMath.efforts].
  final Map<int, int> bests;

  /// The route's shape for a small picture: x and y in turn, 0 to 1, with -1
  /// marking a break in the line.
  final List<double> outline;
  final double kcal;
  final ActivityGoal goal;

  double get speed => movingSec <= 0 ? 0 : distanceM / movingSec;
  double get secondsPerKm => distanceM < 10 ? 0 : movingSec / distanceM * 1000;
  bool get hasRoute => outline.length > 3;

  ActivitySummary copyWith({double? kcal}) => ActivitySummary(
    type: type,
    distanceM: distanceM,
    movingSec: movingSec,
    climbM: climbM,
    splits: splits,
    bests: bests,
    outline: outline,
    kcal: kcal ?? this.kcal,
    goal: goal,
  );

  Map<String, dynamic> toJson() => {
    'type': type.name,
    'distance': distanceM.round(),
    'moving': movingSec,
    'climb': climbM.round(),
    'splits': [for (final s in splits) s.toJson()],
    'bests': {for (final e in bests.entries) '${e.key}': e.value},
    'outline': [for (final v in outline) double.parse(v.toStringAsFixed(3))],
    'kcal': kcal.round(),
    if (!goal.isOpen) 'goal': goal.toJson(),
  };

  factory ActivitySummary.fromJson(Map<dynamic, dynamic> j) => ActivitySummary(
    type: ActivityType.values.asNameMap()[j['type']] ?? ActivityType.run,
    distanceM: (j['distance'] as num?)?.toDouble() ?? 0,
    movingSec: (j['moving'] as num?)?.toInt() ?? 0,
    climbM: (j['climb'] as num?)?.toDouble() ?? 0,
    splits: [for (final s in j['splits'] as List? ?? const []) KmSplit.fromJson(s as List)],
    bests: {
      for (final e in (j['bests'] as Map? ?? const {}).entries)
        int.parse(e.key as String): (e.value as num).toInt(),
    },
    outline: [for (final v in j['outline'] as List? ?? const []) (v as num).toDouble()],
    kcal: (j['kcal'] as num?)?.toDouble() ?? 0,
    goal: ActivityGoal.fromJson(j['goal'] as Map?),
  );
}

/// Sums over a recorded track. All pure, so they are easy to check by hand.
abstract final class TrackMath {
  /// Distances worth a record, in metres.
  static const efforts = {
    1000: '1 km',
    5000: '5 km',
    10000: '10 km',
    21097: 'Half marathon',
    42195: 'Marathon',
  };

  static double metres(double lat1, double lng1, double lat2, double lng2) {
    const r = 6371000.0, rad = math.pi / 180;
    final dLat = (lat2 - lat1) * rad, dLng = (lng2 - lng1) * rad;
    final a =
        math.pow(math.sin(dLat / 2), 2) +
        math.cos(lat1 * rad) * math.cos(lat2 * rad) * math.pow(math.sin(dLng / 2), 2);
    return 2 * r * math.asin(math.min(1, math.sqrt(a)));
  }

  static double _lerp(double a, double b, double t) => a + (b - a) * t;

  /// Moving time for each kilometre. A last scrap under 50 m is left out.
  static List<KmSplit> splits(List<TrackPoint> p, {double every = 1000}) {
    if (p.length < 2) return const [];
    final out = <KmSplit>[];
    var fromT = p.first.moving, fromD = p.first.distance, climb = 0.0;
    var mark = every;
    for (var i = 1; i < p.length; i++) {
      final a = p[i - 1], b = p[i];
      while (b.distance >= mark && b.distance > a.distance) {
        final t = _lerp(a.moving, b.moving, (mark - a.distance) / (b.distance - a.distance));
        out.add(KmSplit(metres: mark - fromD, seconds: t - fromT, climb: climb));
        fromT = t;
        fromD = mark;
        climb = 0;
        mark += every;
      }
      if (!b.starts && a.altitude != null && b.altitude != null) {
        climb += math.max(0, b.altitude! - a.altitude!);
      }
    }
    if (p.last.distance - fromD >= 50) {
      out.add(
        KmSplit(metres: p.last.distance - fromD, seconds: p.last.moving - fromT, climb: climb),
      );
    }
    return out;
  }

  /// Fastest clock time over any stretch of [length] metres, or null if the
  /// track is shorter. Pauses count, as they would in a race.
  static double? best(List<TrackPoint> p, double length) {
    double? best;
    var i = 0;
    for (var j = 1; j < p.length; j++) {
      final from = p[j].distance - length;
      if (from < p.first.distance) continue;
      while (p[i + 1].distance <= from) {
        i++;
      }
      final a = p[i], b = p[i + 1];
      final t = _lerp(a.elapsed, b.elapsed, (from - a.distance) / (b.distance - a.distance));
      final took = p[j].elapsed - t;
      if (best == null || took < best) best = took;
    }
    return best;
  }

  static Map<int, int> bests(List<TrackPoint> p) => {
    for (final m in efforts.keys) m: ?best(p, m.toDouble())?.round(),
  };

  /// At most [most] points, always keeping the ends and every break.
  static List<TrackPoint> thin(List<TrackPoint> p, {int most = 1500}) {
    if (p.length <= most) return p;
    final step = p.length / most;
    var next = 0.0;
    final out = <TrackPoint>[];
    for (var i = 0; i < p.length; i++) {
      final due = i >= next;
      if (due) next += step;
      final breakAhead = i + 1 < p.length && p[i + 1].starts;
      if (due || p[i].starts || breakAhead || i == p.length - 1) out.add(p[i]);
    }
    return out;
  }

  /// See [ActivitySummary.outline].
  static List<double> outline(List<TrackPoint> track, {int most = 60}) {
    final p = thin(track, most: most);
    if (p.length < 2) return const [];
    // A degree of longitude shrinks towards the poles.
    final squeeze = math.cos(p.first.lat * math.pi / 180);
    final xs = [for (final q in p) q.lng * squeeze];
    final ys = [for (final q in p) -q.lat];
    final x0 = xs.reduce(math.min), y0 = ys.reduce(math.min);
    final w = xs.reduce(math.max) - x0, h = ys.reduce(math.max) - y0;
    final size = math.max(w, h);
    if (size <= 0) return const [];
    return [
      for (final (i, q) in p.indexed) ...[
        if (q.starts && i > 0) ...[-1, -1],
        (xs[i] - x0 + (size - w) / 2) / size,
        (ys[i] - y0 + (size - h) / 2) / size,
      ],
    ];
  }

  /// kcal from distance, time and climb, with the ACSM running and walking
  /// equations, and Compendium values by speed for cycling.
  static double kcal({
    required ActivityType type,
    required double metres,
    required double seconds,
    required double weightKg,
    double climb = 0,
  }) {
    if (seconds <= 0) return 0;
    final minutes = seconds / 60;
    final speed = metres / seconds;
    if (type.onWheels) {
      final kmh = speed * 3.6;
      const table = [
        (0.0, 3.5),
        (16.0, 5.8),
        (20.0, 8.0),
        (24.0, 10.0),
        (28.0, 12.0),
        (34.0, 15.8),
      ];
      var met = table.last.$2;
      for (var i = 1; i < table.length; i++) {
        final (v0, m0) = table[i - 1];
        final (v1, m1) = table[i];
        if (kmh < v1) {
          met = _lerp(m0, m1, (kmh - v0) / (v1 - v0));
          break;
        }
      }
      // Lifting the rider uphill, at a quarter efficiency.
      return met * 3.5 * weightKg / 200 * minutes + weightKg * 9.81 * climb / 0.24 / 4184;
    }
    // Nobody covers ground this fast without running, whatever it was called.
    final ran = speed > 2.0;
    final oxygen = ran
        ? 0.2 * metres + 0.9 * climb + 3.5 * minutes
        : 0.1 * metres + 1.8 * climb + 3.5 * minutes;
    return oxygen * weightKg / 1000 * 5;
  }
}

/// Packs a track into whole-number differences: about a tenth of plain JSON.
abstract final class TrackCodec {
  static Map<String, dynamic> encode(List<TrackPoint> p) {
    List<int> diff(int Function(TrackPoint) of) {
      var last = 0;
      return [
        for (final q in p)
          () {
            final v = of(q), d = v - last;
            last = v;
            return d;
          }(),
      ];
    }

    return {
      'lat': diff((q) => (q.lat * 1e5).round()),
      'lng': diff((q) => (q.lng * 1e5).round()),
      'd': diff((q) => (q.distance * 10).round()),
      'm': diff((q) => (q.moving * 10).round()),
      'e': diff((q) => (q.elapsed * 10).round()),
      if (p.any((q) => q.altitude != null)) 'h': diff((q) => ((q.altitude ?? 0) * 10).round()),
      if (p.any((q) => q.bpm != null)) 'b': diff((q) => q.bpm ?? 0),
      's': [
        for (final (i, q) in p.indexed)
          if (q.starts) i,
      ],
    };
  }

  static List<TrackPoint> decode(Map<String, dynamic>? j) {
    if (j == null) return const [];
    List<int>? sums(String key) {
      final raw = j[key] as List?;
      if (raw == null) return null;
      var at = 0;
      return [for (final v in raw) at += (v as num).toInt()];
    }

    final lat = sums('lat')!, lng = sums('lng')!;
    final d = sums('d')!, m = sums('m')!, e = sums('e')!;
    final h = sums('h'), b = sums('b');
    final starts = {for (final i in j['s'] as List? ?? const []) (i as num).toInt()};
    return [
      for (var i = 0; i < lat.length; i++)
        TrackPoint(
          lat: lat[i] / 1e5,
          lng: lng[i] / 1e5,
          distance: d[i] / 10,
          moving: m[i] / 10,
          elapsed: e[i] / 10,
          altitude: h == null ? null : h[i] / 10,
          bpm: b == null || b[i] == 0 ? null : b[i],
          starts: starts.contains(i),
        ),
    ];
  }
}
