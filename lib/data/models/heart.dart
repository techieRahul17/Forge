/// The five training zones, as shares of maximum heart rate.
enum HeartZone { warmUp, easy, steady, hard, max }

extension HeartZoneX on HeartZone {
  String get label => switch (this) {
    HeartZone.warmUp => 'Warm-up',
    HeartZone.easy => 'Easy',
    HeartZone.steady => 'Steady',
    HeartZone.hard => 'Hard',
    HeartZone.max => 'Max',
  };

  /// Where the zone starts. Anything under 60% counts as warm-up.
  double get from => switch (this) {
    HeartZone.warmUp => 0,
    HeartZone.easy => 0.6,
    HeartZone.steady => 0.7,
    HeartZone.hard => 0.8,
    HeartZone.max => 0.9,
  };
}

abstract final class HeartMath {
  /// Tanaka et al. (2001). Closer than 220 minus age for adults over 40.
  static int maxFor(int age) => (208 - 0.7 * age).round();

  static HeartZone zone(int bpm, int maxBpm) =>
      HeartZone.values.lastWhere((z) => bpm >= (maxBpm * z.from).round());

  /// The range of beats for [z], for a label such as "133 to 151".
  static (int, int) range(HeartZone z, int maxBpm) => (
    (maxBpm * z.from).round(),
    z == HeartZone.max ? maxBpm : (maxBpm * HeartZone.values[z.index + 1].from).round() - 1,
  );
}

/// What a sensor saw over one workout.
class HeartSummary {
  const HeartSummary({
    required this.avg,
    required this.max,
    required this.seconds,
    this.zoneSeconds = const [0, 0, 0, 0, 0],
    this.kcal = 0,
    this.source = '',
  });

  final int avg;
  final int max;

  /// Time actually covered by readings, which can be less than the workout.
  final int seconds;

  /// Seconds in each [HeartZone], in order.
  final List<int> zoneSeconds;
  final double kcal;

  /// The device it came from.
  final String source;

  Map<String, dynamic> toJson() => {
    'avg': avg,
    'max': max,
    'seconds': seconds,
    'zones': zoneSeconds,
    'kcal': kcal,
    'source': source,
  };

  factory HeartSummary.fromJson(Map<dynamic, dynamic> j) => HeartSummary(
    avg: (j['avg'] as num).toInt(),
    max: (j['max'] as num).toInt(),
    seconds: (j['seconds'] as num?)?.toInt() ?? 0,
    zoneSeconds:
        (j['zones'] as List?)?.map((e) => (e as num).toInt()).toList() ?? const [0, 0, 0, 0, 0],
    kcal: (j['kcal'] as num?)?.toDouble() ?? 0,
    source: j['source'] as String? ?? '',
  );
}
