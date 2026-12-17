import 'dart:math' as math;

import 'exercise_guide.dart';
import 'user_profile.dart';
import 'workout.dart';

/// A body in real centimetres: what the avatar is drawn from.
///
/// Where the person has used a tape measure, that number is used as is. The
/// rest is worked out from height, weight, sex and body fat:
///
///  * the waist comes from the US Navy body-fat equation solved backwards, so
///    a drawn waist and a body-fat number always agree with each other;
///  * limbs, chest and hips scale with lean and fat mass per metre of height,
///    from a reference man (175 cm, 75 kg, 18%) and woman (163 cm, 62 kg, 27%).
class BodyShape {
  const BodyShape({
    required this.heightCm,
    required this.neck,
    required this.shoulders,
    required this.chest,
    required this.waist,
    required this.hips,
    required this.arm,
    required this.forearm,
    required this.thigh,
    required this.calf,
    required this.fat,
    required this.definition,
  });

  final double heightCm;

  /// Shoulder breadth. Everything else is a circumference.
  final double shoulders;
  final double neck;
  final double chest;
  final double waist;
  final double hips;
  final double arm;
  final double forearm;
  final double thigh;
  final double calf;

  /// 0 is as lean as people get, 1 is very heavy. Softens the drawing.
  final double fat;

  /// How clearly muscles show, 0..1: lean and muscular both count.
  final double definition;

  /// Frontal widths, from circumference. Each part has its own cross-section.
  double get chestWidth => chest / math.pi * 1.14;
  double get waistWidth => waist / math.pi * 1.13;
  double get hipWidth => hips / math.pi * 1.13;

  double get shoulderToWaist => shoulders / waistWidth;
  double get waistToHeight => waist / heightCm;

  factory BodyShape.estimate({
    required Sex sex,
    required double heightCm,
    required double weightKg,
    required double bodyFatPct,
    double? waistCm,
    double? chestCm,
    double? armCm,
    Map<Muscle, double> trained = const {},
  }) {
    if (sex == Sex.other) {
      BodyShape of(Sex s) => BodyShape.estimate(
        sex: s,
        heightCm: heightCm,
        weightKg: weightKg,
        bodyFatPct: bodyFatPct,
        waistCm: waistCm,
        chestCm: chestCm,
        armCm: armCm,
        trained: trained,
      );
      return of(Sex.male).lerpTo(of(Sex.female), 0.5);
    }

    final man = sex == Sex.male;
    final h = heightCm.clamp(120, 230) / 100;
    final w = weightKg.clamp(30, 260);
    final bf = bodyFatPct.clamp(man ? 4.0 : 10.0, 55.0);

    // Mass per metre, against the reference body.
    final lean = (w * (1 - bf / 100) / h) / (man ? 35.1 : 27.8);
    final fat = (w * bf / 100 / h) / (man ? 7.7 : 10.3);

    // A limb is close to a cylinder, so its girth goes with the square root of
    // its mass per metre. [leanShare] is how much of it is not fat.
    double girth(double reference, double leanShare, [List<Muscle> muscles = const []]) {
      final growth = muscles.isEmpty
          ? 0.0
          : muscles.fold(0.0, (a, m) => a + (trained[m] ?? 0)) / muscles.length;
      return reference *
          math.sqrt(leanShare * lean + (1 - leanShare) * fat) *
          (1 + growth.clamp(0.0, 1.0) * 0.03);
    }

    final neck = girth(man ? 38 : 32, 0.9, const [Muscle.traps]);
    final hips = girth(man ? 97 : 98, 0.62, const [Muscle.glutes]);
    final arm = armCm ?? girth(man ? 32 : 28, 0.84, const [Muscle.biceps, Muscle.triceps]);

    final cm = h * 100;
    final logH = math.log(cm) / math.ln10;
    final double waist;
    if (waistCm != null) {
      waist = waistCm;
    } else if (man) {
      final x = (1.0324 + 0.15456 * logH - 495 / (bf + 450)) / 0.19077;
      waist = neck + math.pow(10, x);
    } else {
      final x = (1.29579 + 0.22100 * logH - 495 / (bf + 450)) / 0.35004;
      waist = neck - hips + math.pow(10, x);
    }

    final delts = ((trained[Muscle.sideDelts] ?? 0) + (trained[Muscle.frontDelts] ?? 0)) / 2;
    final muscle = ((lean - 0.75) / 0.6).clamp(0.0, 1.0);
    final leanness = (((man ? 25 : 33) - bf) / 16).clamp(0.0, 1.0);
    final worked = trained.isEmpty
        ? 0.0
        : (trained.values.fold(0.0, (a, b) => a + b) / 8).clamp(0.0, 1.0);

    return BodyShape(
      heightCm: cm,
      neck: neck,
      // Bone, which follows height, plus the muscle and skin on each side.
      shoulders: cm * (man ? 0.228 : 0.217) + arm * 0.30 * (1 + delts * 0.05),
      chest: chestCm ?? girth(man ? 98 : 89, 0.78, const [Muscle.chest, Muscle.lats]),
      waist: waist.clamp(cm * 0.34, cm * 1.05),
      hips: hips,
      arm: arm,
      forearm: girth(man ? 27.5 : 23.5, 0.92, const [Muscle.forearms]),
      thigh: girth(man ? 56 : 57, man ? 0.78 : 0.68, const [Muscle.quads, Muscle.hamstrings]),
      calf: girth(man ? 37 : 35.5, 0.88, const [Muscle.calves]),
      fat: ((bf - (man ? 8 : 16)) / 30).clamp(0.0, 1.0).toDouble(),
      definition: (leanness * (0.5 + 0.5 * muscle) + worked * 0.15 * (0.3 + leanness))
          .clamp(0.0, 1.0)
          .toDouble(),
    );
  }

  BodyShape lerpTo(BodyShape o, double t) {
    double l(double a, double b) => a + (b - a) * t;
    return BodyShape(
      heightCm: l(heightCm, o.heightCm),
      neck: l(neck, o.neck),
      shoulders: l(shoulders, o.shoulders),
      chest: l(chest, o.chest),
      waist: l(waist, o.waist),
      hips: l(hips, o.hips),
      arm: l(arm, o.arm),
      forearm: l(forearm, o.forearm),
      thigh: l(thigh, o.thigh),
      calf: l(calf, o.calf),
      fat: l(fat, o.fat),
      definition: l(definition, o.definition),
    );
  }

  List<double> get _all => [
    heightCm,
    neck,
    shoulders,
    chest,
    waist,
    hips,
    arm,
    forearm,
    thigh,
    calf,
    fat,
    definition,
  ];

  @override
  bool operator ==(Object other) {
    if (other is! BodyShape) return false;
    final a = _all, b = other._all;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(_all);
}

/// What recent workouts did to each muscle.
class MuscleState {
  const MuscleState({this.trained = const {}, this.fresh = const {}});

  /// 0..1 steady work over the last eight weeks. 1 is ten hard sets a week.
  final Map<Muscle, double> trained;

  /// 0..1 how recently and how hard it was hit. Gone after three days, which is
  /// about how long a muscle takes to recover.
  final Map<Muscle, double> fresh;

  static const weeks = 8;
  static const recovery = Duration(hours: 72);

  factory MuscleState.from(
    List<WorkoutSession> sessions,
    ExerciseGuide? Function(String id) guideFor, {
    required DateTime now,
  }) {
    final total = <Muscle, double>{};
    final fresh = <Muscle, double>{};
    for (final s in sessions) {
      final age = now.difference(s.endedAt ?? s.startedAt);
      if (age.inDays >= weeks * 7) continue;
      final session = <Muscle, double>{};
      for (final log in s.logs) {
        final guide = guideFor(log.exerciseId);
        // Ten minutes of cardio asks about as much of a muscle as one hard set.
        final sets = log.completedSets > 0 ? log.completedSets : log.durationMin / 10;
        if (guide == null || sets == 0) continue;
        for (final m in guide.primary) {
          session[m] = (session[m] ?? 0) + sets;
        }
        for (final m in guide.secondary) {
          session[m] = (session[m] ?? 0) + sets * 0.5;
        }
      }
      final left = 1 - age.inMinutes.clamp(0, recovery.inMinutes) / recovery.inMinutes;
      session.forEach((m, sets) {
        total[m] = (total[m] ?? 0) + sets;
        if (left > 0) {
          fresh[m] = math.max(fresh[m] ?? 0, (sets / 6).clamp(0.0, 1.0) * left);
        }
      });
    }
    return MuscleState(
      trained: {for (final e in total.entries) e.key: (e.value / (weeks * 10)).clamp(0.0, 1.0)},
      fresh: fresh,
    );
  }
}

/// Relative Fat Mass (Woolcott and Bergman, 2018): body fat from height and the
/// waist at the navel. In their validation against DXA it beat BMI-based
/// estimates, and it needs nothing but a tape measure.
double relativeFatMass({required Sex sex, required double heightCm, required double waistCm}) {
  final base = switch (sex) {
    Sex.male => 64.0,
    Sex.female => 76.0,
    Sex.other => 70.0,
  };
  return (base - 20 * heightCm / waistCm).clamp(4.0, 60.0);
}
