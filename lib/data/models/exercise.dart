enum MuscleGroup { chest, back, legs, shoulders, arms, core, cardio, fullBody }

enum Equipment { barbell, dumbbell, machine, cable, bodyweight, kettlebell, band, none }

/// What the athlete has to train with. [gym] means "everything".
///
/// Owned gear is a `Set<Gear>`; the empty set is a real answer ("nothing, just
/// me"), not "unknown".
enum Gear { gym, dumbbells, kettlebell, band, pullupBar, jumpRope }

extension GearX on Gear {
  String get label => switch (this) {
    Gear.gym => 'Full gym',
    Gear.dumbbells => 'Dumbbells',
    Gear.kettlebell => 'Kettlebell',
    Gear.band => 'Resistance band',
    Gear.pullupBar => 'Pull-up bar',
    Gear.jumpRope => 'Jump rope',
  };
}

extension GearSetX on Set<Gear> {
  bool get hasGym => contains(Gear.gym);

  /// "Dumbbells, Pull-up bar" — in enum order, whatever order they were picked.
  String get summary => hasGym
      ? Gear.gym.label
      : isEmpty
      ? 'No equipment'
      : Gear.values.where(contains).map((g) => g.label).join(', ');
}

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

extension EquipmentX on Equipment {
  String get label => switch (this) {
    Equipment.barbell => 'Barbell',
    Equipment.dumbbell => 'Dumbbell',
    Equipment.machine => 'Machine',
    Equipment.cable => 'Cable',
    Equipment.bodyweight => 'Bodyweight',
    Equipment.kettlebell => 'Kettlebell',
    Equipment.band => 'Resistance band',
    Equipment.none => 'No equipment',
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
    this.needs,
  });

  final String id;
  final String name;
  final MuscleGroup group;
  final Equipment equipment;
  final double met;
  final bool isCardio;
  final List<String> cues;

  /// Set only when [equipment] alone doesn't say what you must own: a pull-up
  /// is "bodyweight" but needs a bar, an incline press needs a bench.
  final Gear? needs;

  /// The gear required, or null when you need nothing at all.
  Gear? get gear =>
      needs ??
      switch (equipment) {
        Equipment.barbell || Equipment.machine || Equipment.cable => Gear.gym,
        Equipment.dumbbell => Gear.dumbbells,
        Equipment.kettlebell => Gear.kettlebell,
        Equipment.band => Gear.band,
        Equipment.bodyweight || Equipment.none => null,
      };

  /// Doable with no equipment (at most a chair, table or step).
  bool get home => gear == null;

  bool canDoWith(Set<Gear> owned) => gear == null || owned.hasGym || owned.contains(gear);

  /// What to show the user, naming the thing they actually need.
  String get equipmentLabel => switch (needs) {
    Gear.pullupBar || Gear.jumpRope => needs!.label,
    Gear.gym when equipment == Equipment.dumbbell => 'Dumbbell + bench',
    _ => equipment.label,
  };

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'group': group.name,
    'equipment': equipment.name,
    'met': met,
    'isCardio': isCardio,
    'cues': cues,
    'needs': needs?.name,
  };

  factory Exercise.fromJson(Map<dynamic, dynamic> j) => Exercise(
    id: j['id'] as String,
    name: j['name'] as String,
    group: MuscleGroup.values.byName(j['group'] as String),
    equipment: Equipment.values.byName(j['equipment'] as String),
    met: (j['met'] as num).toDouble(),
    isCardio: j['isCardio'] as bool? ?? false,
    cues: (j['cues'] as List?)?.cast<String>() ?? const [],
    needs: j['needs'] == null ? null : Gear.values.byName(j['needs'] as String),
  );
}
