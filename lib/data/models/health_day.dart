/// One day read from Apple Health or Health Connect. Null means the phone or
/// watch has no record, which is not the same as zero.
class HealthDay {
  const HealthDay({
    required this.dayKey,
    this.steps,
    this.sleepMinutes,
    this.restingBpm,
    this.activeKcal,
  });

  final String dayKey;
  final int? steps;

  /// Sleep that ended on this day.
  final int? sleepMinutes;
  final int? restingBpm;
  final int? activeKcal;

  bool get isEmpty =>
      steps == null && sleepMinutes == null && restingBpm == null && activeKcal == null;

  /// "7 h 20 min"
  String? get sleepLabel => switch (sleepMinutes) {
    null => null,
    final m when m < 60 => '$m min',
    final m when m % 60 == 0 => '${m ~/ 60} h',
    final m => '${m ~/ 60} h ${m % 60} min',
  };

  Map<String, dynamic> toJson() => {
    'dayKey': dayKey,
    'steps': steps,
    'sleep': sleepMinutes,
    'resting': restingBpm,
    'active': activeKcal,
  };

  factory HealthDay.fromJson(Map<dynamic, dynamic> j) => HealthDay(
    dayKey: j['dayKey'] as String,
    steps: (j['steps'] as num?)?.toInt(),
    sleepMinutes: (j['sleep'] as num?)?.toInt(),
    restingBpm: (j['resting'] as num?)?.toInt(),
    activeKcal: (j['active'] as num?)?.toInt(),
  );
}
