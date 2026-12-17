import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'body_shape.dart';
import 'exercise_guide.dart';
import 'user_profile.dart';

/// Visual tiers the avatar climbs as training volume accumulates. Purely
/// cosmetic, but it is the app's main long-horizon reward loop.
enum AvatarTier { rookie, grinder, athlete, beast, legend }

extension AvatarTierX on AvatarTier {
  String get label => switch (this) {
    AvatarTier.rookie => 'Rookie',
    AvatarTier.grinder => 'Grinder',
    AvatarTier.athlete => 'Athlete',
    AvatarTier.beast => 'Beast',
    AvatarTier.legend => 'Legend',
  };

  /// Lifetime volume in kg required to reach the tier.
  double get volumeGate => switch (this) {
    AvatarTier.rookie => 0,
    AvatarTier.grinder => 25000,
    AvatarTier.athlete => 120000,
    AvatarTier.beast => 400000,
    AvatarTier.legend => 1000000,
  };

  AvatarTier? get next {
    final i = AvatarTier.values.indexOf(this);
    return i + 1 < AvatarTier.values.length ? AvatarTier.values[i + 1] : null;
  }
}

/// Skin and hair palettes for the figure.
abstract final class AvatarLook {
  static const skins = <Color>[
    Color(0xFFF7D9C4),
    Color(0xFFEFC8A6),
    Color(0xFFD9A57A),
    Color(0xFFB57A4D),
    Color(0xFF8D5524),
    Color(0xFF5C3317),
  ];

  static const hairs = <Color>[
    Color(0xFF2B2119),
    Color(0xFF6B4423),
    Color(0xFFC89F5A),
    Color(0xFF9B2C2C),
    Color(0xFF4A4E57),
    Color(0xFF6D28D9),
  ];

  /// Hair silhouettes the painter knows how to draw.
  static const hairStyles = <String>['Crop', 'Buzz', 'Tied back', 'Long', 'Bun', 'Curls', 'Bald'];

  static const facialHair = <String>['None', 'Stubble', 'Beard'];

  static Color skin(int i) => skins[i.abs() % skins.length];
  static Color hair(int i) => hairs[i.abs() % hairs.length];
}

/// Everything the avatar painter needs: a body in centimetres, a face, and what
/// the person has earned.
class AvatarSpec {
  const AvatarSpec({
    required this.body,
    required this.shoulder,
    required this.waist,
    required this.muscle,
    required this.height,
    required this.tier,
    required this.tierProgress,
    required this.sex,
    this.glow = 0.4,
    this.hasBelt = false,
    this.hasBand = false,
    this.hasWraps = false,
    this.skinIndex = 2,
    this.hairIndex = 0,
    this.hairStyle = 0,
    this.pump = 0,
    this.fresh = const {},
    this.skinColor,
    this.hairColor,
    this.facialHair = 0,
    this.glasses = false,
  });

  final BodyShape body;

  /// 0..1 per muscle: how recently it was trained. See [MuscleState.fresh].
  final Map<Muscle, double> fresh;

  /// Shoulder breadth, driven by lean mass.
  final double shoulder;

  /// Waist thickness, driven by body-fat percentage.
  final double waist;

  /// Definition of arms/legs and the visibility of muscle striations.
  final double muscle;

  /// Overall figure height within its box.
  final double height;

  final AvatarTier tier;

  /// 0..1 through the current tier toward the next one.
  final double tierProgress;

  final Sex sex;
  final double glow;
  final bool hasBelt;
  final bool hasBand;
  final bool hasWraps;

  final int skinIndex;
  final int hairIndex;
  final int hairStyle;

  /// 0..1 recent training load. Adds a little fullness and vascularity so the
  /// figure visibly responds to *this week*, not just lifetime totals — a body
  /// that only changes every 25,000 kg would feel dead.
  final double pump;

  /// Exact colours, when the person matched them to a photo.
  final Color? skinColor;
  final Color? hairColor;
  final int facialHair;
  final bool glasses;

  Color get skin => skinColor ?? AvatarLook.skin(skinIndex);
  Color get hair => hairColor ?? AvatarLook.hair(hairIndex);

  /// Shoulder width over waist width. Around 1.6 is strongly V-shaped.
  double get taper => body.shoulderToWaist;

  /// Derives the figure from real measurements plus training history.
  ///
  /// [lifetimeVolumeKg] only drives cosmetics (tier, gear, glow); the silhouette
  /// itself comes from body composition so it stays honest.
  factory AvatarSpec.fromProfile(
    UserProfile p, {
    double lifetimeVolumeKg = 0,
    int streak = 0,
    double recentVolumeKg = 0,
    double? waistCm,
    double? chestCm,
    double? armCm,
    MuscleState muscles = const MuscleState(),
  }) {
    final bf = p.estimatedBodyFat;
    // Lean mass index: lean kg per m^2. ~16 is average, ~22+ is very muscular.
    final lmi = p.leanMassKg / math.pow(p.heightCm / 100, 2);

    final muscle = ((lmi - 14) / 9).clamp(0.0, 1.0).toDouble();
    final waist = ((bf - 8) / 30).clamp(0.05, 1.0).toDouble();
    final shoulder = (0.42 + muscle * 0.5 + waist * 0.12).clamp(0.0, 1.0).toDouble();
    final height = ((p.heightCm - 145) / 55).clamp(0.0, 1.0).toDouble();

    final tier = AvatarTier.values.lastWhere(
      (t) => lifetimeVolumeKg >= t.volumeGate,
      orElse: () => AvatarTier.rookie,
    );
    final next = tier.next;
    final progress = next == null
        ? 1.0
        : ((lifetimeVolumeKg - tier.volumeGate) / (next.volumeGate - tier.volumeGate))
              .clamp(0.0, 1.0)
              .toDouble();

    return AvatarSpec(
      body: BodyShape.estimate(
        sex: p.sex,
        heightCm: p.heightCm,
        weightKg: p.weightKg,
        bodyFatPct: bf.toDouble(),
        waistCm: waistCm,
        chestCm: chestCm,
        armCm: armCm,
        trained: muscles.trained,
      ),
      fresh: muscles.fresh,
      shoulder: shoulder,
      waist: waist,
      muscle: muscle,
      height: height,
      tier: tier,
      tierProgress: progress,
      sex: p.sex,
      glow: (0.25 + streak / 30).clamp(0.25, 1.0).toDouble(),
      hasBelt: tier.index >= AvatarTier.athlete.index,
      hasBand: streak >= 7,
      hasWraps: tier.index >= AvatarTier.beast.index,
      skinIndex: p.skinTone,
      hairIndex: p.avatarSeed.abs() % AvatarLook.hairs.length,
      hairStyle: p.hairStyle,
      skinColor: p.skinColor == null ? null : Color(p.skinColor!),
      hairColor: p.hairColor == null ? null : Color(p.hairColor!),
      facialHair: p.facialHair,
      glasses: p.glasses,
      // ~20,000 kg in a week is a serious block of training.
      pump: (recentVolumeKg / 20000).clamp(0.0, 1.0).toDouble(),
    );
  }

  AvatarSpec lerpTo(AvatarSpec other, double t) => AvatarSpec(
    body: body.lerpTo(other.body, t),
    fresh: t > 0.5 ? other.fresh : fresh,
    shoulder: shoulder + (other.shoulder - shoulder) * t,
    waist: waist + (other.waist - waist) * t,
    muscle: muscle + (other.muscle - muscle) * t,
    height: height + (other.height - height) * t,
    tier: t > 0.5 ? other.tier : tier,
    tierProgress: tierProgress + (other.tierProgress - tierProgress) * t,
    sex: other.sex,
    glow: glow + (other.glow - glow) * t,
    hasBelt: t > 0.5 ? other.hasBelt : hasBelt,
    hasBand: t > 0.5 ? other.hasBand : hasBand,
    hasWraps: t > 0.5 ? other.hasWraps : hasWraps,
    skinIndex: t > 0.5 ? other.skinIndex : skinIndex,
    hairIndex: t > 0.5 ? other.hairIndex : hairIndex,
    hairStyle: t > 0.5 ? other.hairStyle : hairStyle,
    pump: pump + (other.pump - pump) * t,
    skinColor: skinColor == null && other.skinColor == null
        ? null
        : Color.lerp(skin, other.skin, t),
    hairColor: hairColor == null && other.hairColor == null
        ? null
        : Color.lerp(hair, other.hair, t),
    facialHair: t > 0.5 ? other.facialHair : facialHair,
    glasses: t > 0.5 ? other.glasses : glasses,
  );

  @override
  bool operator ==(Object other) =>
      other is AvatarSpec &&
      other.body == body &&
      mapEquals(other.fresh, fresh) &&
      other.shoulder == shoulder &&
      other.waist == waist &&
      other.muscle == muscle &&
      other.height == height &&
      other.tier == tier &&
      other.tierProgress == tierProgress &&
      other.sex == sex &&
      other.glow == glow &&
      other.hasBelt == hasBelt &&
      other.hasBand == hasBand &&
      other.hasWraps == hasWraps &&
      other.skinIndex == skinIndex &&
      other.hairIndex == hairIndex &&
      other.hairStyle == hairStyle &&
      other.pump == pump &&
      other.skinColor == skinColor &&
      other.hairColor == hairColor &&
      other.facialHair == facialHair &&
      other.glasses == glasses;

  @override
  int get hashCode => Object.hash(
    body,
    shoulder,
    waist,
    muscle,
    height,
    tier,
    tierProgress,
    sex,
    glow,
    hasBelt,
    hasBand,
    hasWraps,
    skinIndex,
    hairIndex,
    hairStyle,
    pump,
    Object.hash(skinColor, hairColor, facialHair, glasses),
  );
}
