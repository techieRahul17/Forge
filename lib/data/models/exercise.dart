enum MuscleGroup { chest, back, legs, shoulders, arms, core, cardio, fullBody }

enum Equipment { barbell, dumbbell, machine, cable, bodyweight, kettlebell, none }

extension MuscleGroupX on MuscleGroup {
  String get label => switch (this) {
        MuscleGroup.chest => 'Chest',
        MuscleGroup.back => 'Back',
        MuscleGroup.legs => 'Legs',
        MuscleGroup.shoulders => 'Shoulders',
        MuscleGroup.arms => 'Arms',
        MuscleGroup.core => 'Core',
        MuscleGroup.cardio => 'Cardio',
        MuscleGroup.fullBody => 'Full body',
      };
}

/// A movement in the exercise library.
///
/// [met] is the Metabolic Equivalent of Task used to estimate calorie burn:
/// kcal/min = MET * 3.5 * bodyweightKg / 200.
class Exercise {
  const Exercise({
    required this.id,
    required this.name,
    required this.group,
    required this.equipment,
    required this.met,
    this.isCardio = false,
    this.cues = const [],
  });

  final String id;
  final String name;
  final MuscleGroup group;
  final Equipment equipment;
  final double met;
  final bool isCardio;
  final List<String> cues;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'group': group.name,
        'equipment': equipment.name,
        'met': met,
        'isCardio': isCardio,
        'cues': cues,
      };

  factory Exercise.fromJson(Map<dynamic, dynamic> j) => Exercise(
        id: j['id'] as String,
        name: j['name'] as String,
        group: MuscleGroup.values.byName(j['group'] as String),
        equipment: Equipment.values.byName(j['equipment'] as String),
        met: (j['met'] as num).toDouble(),
        isCardio: j['isCardio'] as bool? ?? false,
        cues: (j['cues'] as List?)?.cast<String>() ?? const [],
      );
}
