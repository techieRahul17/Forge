import 'dart:math' as math;

import 'exercise.dart';

enum Sex { male, female, other }

enum FitnessGoal { loseFat, buildMuscle, getStronger, stayHealthy }

enum ActivityLevel { sedentary, light, moderate, high, athlete }

extension FitnessGoalX on FitnessGoal {
  String get label => switch (this) {
    FitnessGoal.loseFat => 'Lose fat',
    FitnessGoal.buildMuscle => 'Build muscle',
    FitnessGoal.getStronger => 'Get stronger',
    FitnessGoal.stayHealthy => 'Stay healthy',
  };

  /// Calorie delta applied on top of TDEE.
  double get kcalDelta => switch (this) {
    FitnessGoal.loseFat => -450,
    FitnessGoal.buildMuscle => 300,
    FitnessGoal.getStronger => 150,
    FitnessGoal.stayHealthy => 0,
  };

  /// Grams of protein per kg of bodyweight.
  double get proteinPerKg => switch (this) {
    FitnessGoal.loseFat => 2.2,
    FitnessGoal.buildMuscle => 2.0,
    FitnessGoal.getStronger => 1.9,
    FitnessGoal.stayHealthy => 1.6,
  };
}

extension ActivityLevelX on ActivityLevel {
  String get label => switch (this) {
    ActivityLevel.sedentary => 'Mostly sitting',
    ActivityLevel.light => 'Lightly active',
    ActivityLevel.moderate => 'Moderately active',
    ActivityLevel.high => 'Very active',
    ActivityLevel.athlete => 'Athlete',
  };

  double get multiplier => switch (this) {
    ActivityLevel.sedentary => 1.2,
    ActivityLevel.light => 1.375,
    ActivityLevel.moderate => 1.55,
    ActivityLevel.high => 1.725,
    ActivityLevel.athlete => 1.9,
  };
}

/// Everything the app knows about the athlete. Immutable — mutate through
/// [copyWith] so Riverpod can diff cheaply.
class UserProfile {
  const UserProfile({
    required this.id,
    required this.name,
    required this.sex,
    required this.age,
    required this.heightCm,
    required this.weightKg,
    required this.goal,
    required this.activity,
    this.bodyFatPct,
    this.targetWeightKg,
    this.avatarSeed = 0,
    this.createdAt,
    this.weeklyWorkoutTarget = 4,
    this.dpId = '',
    this.favouriteMuscle,
    this.favouriteExerciseId,
    this.skinTone = 2,
    this.hairStyle = 0,
    this.gear = const {Gear.gym},
    this.skinColor,
    this.hairColor,
    this.facialHair = 0,
    this.glasses = false,
  });

  final String id;
  final String name;
  final Sex sex;
  final int age;
  final double heightCm;
  final double weightKg;
  final double? bodyFatPct;
  final double? targetWeightKg;
  final FitnessGoal goal;
  final ActivityLevel activity;
  final int avatarSeed;
  final DateTime? createdAt;
  final int weeklyWorkoutTarget;

  /// Chosen cartoon display picture (see `GymCartoons`). Empty means "show my
  /// body avatar instead" — the physique figure stays the default because it
  /// is the thing that actually changes as you train.
  final String dpId;

  /// Shown on the profile card; also biases the coach's suggestions.
  final MuscleGroup? favouriteMuscle;
  final String? favouriteExerciseId;

  /// Index into the avatar's skin and hair palettes. Kept on the profile rather
  /// than derived from [avatarSeed] so the two can be picked independently.
  final int skinTone;
  final int hairStyle;

  /// Exact colours, ARGB, when the person matched them to a photo or fine-tuned
  /// them. Null means "use the palette entry".
  final int? skinColor;
  final int? hairColor;

  /// Index into `AvatarLook.facialHair`.
  final int facialHair;
  final bool glasses;

  /// Equipment the athlete can use. Filters the library and adapts plans.
  /// Defaults to a full gym, so profiles saved before this existed see
  /// everything, exactly as they did.
  final Set<Gear> gear;

  bool get usesCartoonDp => dpId.isNotEmpty;

  // ---- Derived body metrics ----

  double get bmi => weightKg / math.pow(heightCm / 100, 2);

  String get bmiBand {
    final b = bmi;
    if (b < 18.5) return 'Underweight';
    if (b < 25) return 'Healthy';
    if (b < 30) return 'Overweight';
    return 'Obese';
  }

  /// Deurenberg estimate, used when the user has not measured body fat.
  double get estimatedBodyFat =>
      bodyFatPct ?? (1.20 * bmi + 0.23 * age - 10.8 * (sex == Sex.male ? 1 : 0) - 5.4).clamp(3, 60);

  double get leanMassKg => weightKg * (1 - estimatedBodyFat / 100);

  /// Mifflin-St Jeor basal metabolic rate.
  double get bmr {
    final s = switch (sex) {
      Sex.male => 5.0,
      Sex.female => -161.0,
      Sex.other => -78.0,
    };
    return 10 * weightKg + 6.25 * heightCm - 5 * age + s;
  }

  /// Total daily energy expenditure before workout burn.
  double get tdee => bmr * activity.multiplier;

  /// Daily calorie target for the chosen goal.
  int get calorieTarget => (tdee + goal.kcalDelta).round();

  int get proteinTargetG => (weightKg * goal.proteinPerKg).round();
  int get fatTargetG => (calorieTarget * 0.27 / 9).round();
  int get carbTargetG =>
      ((calorieTarget - proteinTargetG * 4 - fatTargetG * 9) / 4).round().clamp(0, 1000);

  /// Baseline water goal in millilitres.
  int get waterTargetMl => (weightKg * 35).round();

  UserProfile copyWith({
    String? name,
    Sex? sex,
    int? age,
    double? heightCm,
    double? weightKg,
    double? bodyFatPct,
    double? targetWeightKg,
    FitnessGoal? goal,
    ActivityLevel? activity,
    int? avatarSeed,
    int? weeklyWorkoutTarget,
    String? dpId,
    MuscleGroup? favouriteMuscle,
    String? favouriteExerciseId,
    int? skinTone,
    int? hairStyle,
    Set<Gear>? gear,
    int? skinColor,
    int? hairColor,
    int? facialHair,
    bool? glasses,
    // Back to the palette colours.
    bool clearSkinColor = false,
    bool clearHairColor = false,
    // `copyWith` cannot distinguish "leave it" from "clear it" for nullable
    // fields, so clearing the favourites is an explicit opt-in.
    bool clearFavourites = false,
  }) => UserProfile(
    id: id,
    name: name ?? this.name,
    sex: sex ?? this.sex,
    age: age ?? this.age,
    heightCm: heightCm ?? this.heightCm,
    weightKg: weightKg ?? this.weightKg,
    bodyFatPct: bodyFatPct ?? this.bodyFatPct,
    targetWeightKg: targetWeightKg ?? this.targetWeightKg,
    goal: goal ?? this.goal,
    activity: activity ?? this.activity,
    avatarSeed: avatarSeed ?? this.avatarSeed,
    createdAt: createdAt,
    weeklyWorkoutTarget: weeklyWorkoutTarget ?? this.weeklyWorkoutTarget,
    dpId: dpId ?? this.dpId,
    favouriteMuscle: clearFavourites ? null : (favouriteMuscle ?? this.favouriteMuscle),
    favouriteExerciseId: clearFavourites ? null : (favouriteExerciseId ?? this.favouriteExerciseId),
    skinTone: skinTone ?? this.skinTone,
    hairStyle: hairStyle ?? this.hairStyle,
    gear: gear ?? this.gear,
    skinColor: clearSkinColor ? null : (skinColor ?? this.skinColor),
    hairColor: clearHairColor ? null : (hairColor ?? this.hairColor),
    facialHair: facialHair ?? this.facialHair,
    glasses: glasses ?? this.glasses,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'sex': sex.name,
    'age': age,
    'heightCm': heightCm,
    'weightKg': weightKg,
    'bodyFatPct': bodyFatPct,
    'targetWeightKg': targetWeightKg,
    'goal': goal.name,
    'activity': activity.name,
    'avatarSeed': avatarSeed,
    'createdAt': createdAt?.toIso8601String(),
    'weeklyWorkoutTarget': weeklyWorkoutTarget,
    'dpId': dpId,
    'favouriteMuscle': favouriteMuscle?.name,
    'favouriteExerciseId': favouriteExerciseId,
    'skinTone': skinTone,
    'hairStyle': hairStyle,
    'gear': [for (final g in gear) g.name],
    'skinColor': skinColor,
    'hairColor': hairColor,
    'facialHair': facialHair,
    'glasses': glasses,
  };

  factory UserProfile.fromJson(Map<dynamic, dynamic> j) => UserProfile(
    id: j['id'] as String,
    name: j['name'] as String,
    sex: Sex.values.byName(j['sex'] as String? ?? 'other'),
    age: (j['age'] as num).toInt(),
    heightCm: (j['heightCm'] as num).toDouble(),
    weightKg: (j['weightKg'] as num).toDouble(),
    bodyFatPct: (j['bodyFatPct'] as num?)?.toDouble(),
    targetWeightKg: (j['targetWeightKg'] as num?)?.toDouble(),
    goal: FitnessGoal.values.byName(j['goal'] as String? ?? 'stayHealthy'),
    activity: ActivityLevel.values.byName(j['activity'] as String? ?? 'moderate'),
    avatarSeed: (j['avatarSeed'] as num?)?.toInt() ?? 0,
    createdAt: j['createdAt'] == null ? null : DateTime.parse(j['createdAt'] as String),
    weeklyWorkoutTarget: (j['weeklyWorkoutTarget'] as num?)?.toInt() ?? 4,
    dpId: j['dpId'] as String? ?? '',
    favouriteMuscle: j['favouriteMuscle'] == null
        ? null
        : MuscleGroup.values.byName(j['favouriteMuscle'] as String),
    favouriteExerciseId: j['favouriteExerciseId'] as String?,
    skinTone: (j['skinTone'] as num?)?.toInt() ?? 2,
    hairStyle: (j['hairStyle'] as num?)?.toInt() ?? 0,
    gear: switch (j['gear']) {
      final List<dynamic> names => {
        for (final g in Gear.values)
          if (names.contains(g.name)) g,
      },
      _ => const {Gear.gym},
    },
    skinColor: (j['skinColor'] as num?)?.toInt(),
    hairColor: (j['hairColor'] as num?)?.toInt(),
    facialHair: (j['facialHair'] as num?)?.toInt() ?? 0,
    glasses: j['glasses'] as bool? ?? false,
  );
}
