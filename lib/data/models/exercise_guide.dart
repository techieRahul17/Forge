/// Individual muscles, finer-grained than [MuscleGroup], so a guide can say
/// *which* part of the shoulder or back a movement trains and the muscle map
/// can light up exactly that region.
enum Muscle {
  chest,
  frontDelts,
  sideDelts,
  rearDelts,
  traps,
  upperBack,
  lats,
  lowerBack,
  biceps,
  triceps,
  forearms,
  abs,
  obliques,
  hipFlexors,
  glutes,
  quads,
  hamstrings,
  adductors,
  calves,
}

extension MuscleX on Muscle {
  String get label => switch (this) {
    Muscle.chest => 'Chest',
    Muscle.frontDelts => 'Front delts',
    Muscle.sideDelts => 'Side delts',
    Muscle.rearDelts => 'Rear delts',
    Muscle.traps => 'Traps',
    Muscle.upperBack => 'Upper back',
    Muscle.lats => 'Lats',
    Muscle.lowerBack => 'Lower back',
    Muscle.biceps => 'Biceps',
    Muscle.triceps => 'Triceps',
    Muscle.forearms => 'Forearms',
    Muscle.abs => 'Abs',
    Muscle.obliques => 'Obliques',
    Muscle.hipFlexors => 'Hip flexors',
    Muscle.glutes => 'Glutes',
    Muscle.quads => 'Quads',
    Muscle.hamstrings => 'Hamstrings',
    Muscle.adductors => 'Adductors',
    Muscle.calves => 'Calves',
  };
}

enum Difficulty { beginner, intermediate, advanced }

extension DifficultyX on Difficulty {
  String get label => switch (this) {
    Difficulty.beginner => 'Beginner',
    Difficulty.intermediate => 'Intermediate',
    Difficulty.advanced => 'Advanced',
  };

  /// 1–3, for the little difficulty pips.
  int get level => index + 1;
}

enum Mechanic { compound, isolation, cardio, isometric }

extension MechanicX on Mechanic {
  String get label => switch (this) {
    Mechanic.compound => 'Compound',
    Mechanic.isolation => 'Isolation',
    Mechanic.cardio => 'Conditioning',
    Mechanic.isometric => 'Isometric hold',
  };
}

/// How-to content for one exercise: which muscles it trains, the steps, the
/// tips, the usual mistakes, and which animated demo to play.
///
/// Kept apart from `Exercise` (which is stored inside saved routines and
/// sessions) so guide copy can be rewritten in an update without migrating
/// anybody's data.
class ExerciseGuide {
  const ExerciseGuide({
    required this.exerciseId,
    required this.primary,
    this.secondary = const [],
    required this.steps,
    this.tips = const [],
    this.mistakes = const [],
    this.difficulty = Difficulty.beginner,
    required this.mechanic,
    required this.demo,
    this.tempo,
    this.videoUrl,
  });

  final String exerciseId;
  final List<Muscle> primary;
  final List<Muscle> secondary;
  final List<String> steps;
  final List<String> tips;
  final List<String> mistakes;
  final Difficulty difficulty;
  final Mechanic mechanic;

  /// Id of the animated demo in `ExerciseDemos`.
  final String demo;

  /// Suggested rep tempo, e.g. "3s down · 1s up".
  final String? tempo;

  /// Optional link to a filmed demo. The animated demo always works offline.
  final String? videoUrl;

  List<Muscle> get allMuscles => [...primary, ...secondary];
}
