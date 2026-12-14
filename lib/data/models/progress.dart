/// A body measurement checkpoint — one row per weigh-in.
class BodyLog {
  const BodyLog({
    required this.dayKey,
    required this.weightKg,
    this.bodyFatPct,
    this.waistCm,
    this.chestCm,
    this.armCm,
    this.note = '',
  });

  final String dayKey;
  final double weightKg;
  final double? bodyFatPct;
  final double? waistCm;
  final double? chestCm;
  final double? armCm;
  final String note;

  DateTime get date => DateTime.parse(dayKey);

  Map<String, dynamic> toJson() => {
    'dayKey': dayKey,
    'weightKg': weightKg,
    'bodyFatPct': bodyFatPct,
    'waistCm': waistCm,
    'chestCm': chestCm,
    'armCm': armCm,
    'note': note,
  };

  factory BodyLog.fromJson(Map<dynamic, dynamic> j) => BodyLog(
    dayKey: j['dayKey'] as String,
    weightKg: (j['weightKg'] as num).toDouble(),
    bodyFatPct: (j['bodyFatPct'] as num?)?.toDouble(),
    waistCm: (j['waistCm'] as num?)?.toDouble(),
    chestCm: (j['chestCm'] as num?)?.toDouble(),
    armCm: (j['armCm'] as num?)?.toDouble(),
    note: j['note'] as String? ?? '',
  );
}

/// A personal record surfaced after a session ("new best bench 1RM").
class PersonalRecord {
  const PersonalRecord({
    required this.exerciseId,
    required this.exerciseName,
    required this.value,
    required this.previous,
    required this.achievedAt,
    this.kind = PrKind.oneRepMax,
  });

  final String exerciseId;
  final String exerciseName;
  final double value;
  final double previous;
  final DateTime achievedAt;
  final PrKind kind;

  double get delta => value - previous;
  bool get isFirstEver => previous <= 0;
}

enum PrKind { oneRepMax, volume, reps }

/// One point on any of the progress charts.
class ChartPoint {
  const ChartPoint(this.x, this.y, {this.label = ''});
  final double x;
  final double y;
  final String label;
}

/// Aggregate lifetime numbers shown on the profile + progress hero.
class LifetimeStats {
  const LifetimeStats({
    this.totalVolumeKg = 0,
    this.totalCaloriesBurned = 0,
    this.totalWorkouts = 0,
    this.totalSets = 0,
    this.totalReps = 0,
    this.totalMinutes = 0,
    this.totalDistanceKm = 0,
    this.currentStreak = 0,
    this.longestStreak = 0,
  });

  final double totalVolumeKg;
  final double totalCaloriesBurned;
  final int totalWorkouts;
  final int totalSets;
  final int totalReps;
  final int totalMinutes;

  /// Runs, rides, walks and hikes.
  final double totalDistanceKm;
  final int currentStreak;
  final int longestStreak;

  /// Fun equivalences used in the celebration sheet.
  /// An adult African elephant is ~6,000 kg.
  double get elephantsLifted => totalVolumeKg / 6000;
  double get burgersBurned => totalCaloriesBurned / 550;
}
