import 'package:flutter/material.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models/user_profile.dart';
import '../../data/models/avatar.dart';
import '../../data/models/body_shape.dart';
import '../../features/body/providers/body_provider.dart';
import 'avatar_painter.dart';
import 'athlete_portrait.dart';

/// Animated wrapper around [AvatarPainter].
///
/// Two animations run: slow breathing, and a tween whenever the [spec] changes
/// so the body visibly *morphs* after a weigh-in instead of snapping. Breathing
/// only moves a finished picture, so the figure is not redrawn every frame.
class AvatarView extends StatefulWidget {
  const AvatarView({
    super.key,
    required this.spec,
    this.size = 220,
    this.aspect = 1,
    this.accent,
    this.animated = true,
    this.back = false,
    this.showTraining = false,
  });

  final AvatarSpec spec;

  /// Height. The width is this times [aspect].
  final double size;
  final double aspect;
  final Color? accent;
  final bool animated;
  final bool back;
  final bool showTraining;

  @override
  State<AvatarView> createState() => _AvatarViewState();
}

class _AvatarViewState extends State<AvatarView> with TickerProviderStateMixin {
  late final AnimationController _breath;
  late final AnimationController _morph;
  late AvatarSpec _from;
  late AvatarSpec _to;

  @override
  void initState() {
    super.initState();
    _from = widget.spec;
    _to = widget.spec;
    _breath = AnimationController(vsync: this, duration: const Duration(seconds: 4));
    _morph = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
      value: 1,
    );
    if (widget.animated) _breath.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant AvatarView old) {
    super.didUpdateWidget(old);
    if (old.spec != widget.spec) {
      _from = _from.lerpTo(_to, Curves.easeInOutCubic.transform(_morph.value));
      _to = widget.spec;
      _morph.forward(from: 0);
    }
    if (widget.animated && !_breath.isAnimating) {
      _breath.repeat(reverse: true);
    } else if (!widget.animated && _breath.isAnimating) {
      _breath.stop();
    }
  }

  @override
  void dispose() {
    _breath.dispose();
    _morph.dispose();
    super.dispose();
  }

  Color get _accent =>
      widget.accent ??
      switch (_to.tier) {
        AvatarTier.rookie => AppColors.lime,
        AvatarTier.grinder => AppColors.lime,
        AvatarTier.athlete => AppColors.pink,
        AvatarTier.beast => AppColors.pink,
        AvatarTier.legend => AppColors.lime,
      };

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size * widget.aspect,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _breath,
        builder: (context, child) {
          final t = Curves.easeInOut.transform(_breath.value);
          return Transform.scale(
            alignment: Alignment.bottomCenter,
            scaleX: 1 + t * 0.006,
            scaleY: 1 + t * 0.004,
            child: child,
          );
        },
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _morph,
            builder: (context, _) => CustomPaint(
              size: Size(widget.size * widget.aspect, widget.size),
              painter: AvatarPainter(
                spec: _from.lerpTo(_to, Curves.easeInOutCubic.transform(_morph.value)),
                accent: _accent,
                back: widget.back,
                showTraining: widget.showTraining,
                // Below about 60 px a face and muscles turn to mush.
                detail: widget.size >= 60,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The user's face across the app: their photo or cartoon if they picked one,
/// otherwise the body avatar.
///
/// Every surface that shows "you" goes through this, so switching your DP in
/// the profile changes the home header, the leaderboard and the chat list at
/// once — no screen gets to decide for itself.
class ForgeAvatar extends ConsumerWidget {
  const ForgeAvatar({
    super.key,
    required this.spec,
    this.dpId = '',
    this.size = 120,
    this.animated = true,
    this.accent,
  });

  final AvatarSpec? spec;
  final String dpId;
  final double size;
  final bool animated;
  final Color? accent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final photo = switch (dpId) {
      photoDpId => ref.watch(latestPhotoProvider),
      faceDpId => ref.watch(facePhotoProvider),
      _ => null,
    };
    if (photo != null) {
      return ClipOval(
        child: Image.memory(
          photo,
          width: size,
          height: size,
          fit: BoxFit.cover,
          // A face photo is already framed; faces sit high in a body photo.
          alignment: dpId == faceDpId ? Alignment.center : const Alignment(0, -0.6),
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
        ),
      );
    }

    final s = spec;
    if (dpId == bodyDpId) {
      if (s == null) return SizedBox(width: size, height: size);
      return AvatarView(spec: s, size: size, animated: animated, accent: accent);
    }

    // A chosen athlete, or the default one, in the person's own colours.
    final base = AthleteLook.byDpId(dpId) ?? AthleteLook.forSeed(0, sex: s?.sex);
    return AthletePortrait(look: s == null ? base : base.tintedFor(s), size: size);
  }
}

/// Small circular avatar used in leaderboards, story rings and chat lists.
///
/// Rivals have no real body data, so they are drawn from a deterministic
/// pseudo-random spec keyed on [seed] — same person, same silhouette, always.
class AvatarChip extends StatelessWidget {
  const AvatarChip({super.key, required this.seed, this.spec, this.size = 44, this.accent});

  final int seed;

  /// A real body to draw instead of the one made up from [seed].
  final AvatarSpec? spec;
  final double size;
  final Color? accent;

  static AvatarSpec specForSeed(int seed) {
    double frac(int salt) => ((seed * 2654435761 + salt * 40503).abs() % 1000) / 1000;
    final sex = seed.isEven ? Sex.male : Sex.female;
    final height = (sex == Sex.male ? 166.0 : 154.0) + frac(4) * 20;
    return AvatarSpec(
      body: BodyShape.estimate(
        sex: sex,
        heightCm: height,
        weightKg: (20.5 + frac(3) * 6.5) * height * height / 10000,
        bodyFatPct: (sex == Sex.male ? 11 : 19) + frac(2) * 14,
      ),
      shoulder: 0.45 + frac(1) * 0.45,
      waist: 0.15 + frac(2) * 0.5,
      muscle: 0.3 + frac(3) * 0.6,
      height: 0.3 + frac(4) * 0.5,
      tier: AvatarTier.values[(seed.abs() + 1) % AvatarTier.values.length],
      tierProgress: frac(5),
      sex: sex,
      glow: 0.35,
      skinIndex: (frac(6) * AvatarLook.skins.length).floor(),
      hairIndex: (frac(7) * AvatarLook.hairs.length).floor(),
      hairStyle: (frac(8) * 6).floor(),
      facialHair: sex == Sex.male && frac(9) > 0.55 ? 1 + (frac(10) * 2).floor() : 0,
      glasses: frac(11) > 0.8,
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = spec;
    if (s == null) {
      // The same person as their body avatar: same sex, skin, hair and beard.
      final body = specForSeed(seed);
      return AthletePortrait(
        look: AthleteLook.forSeed(seed, sex: body.sex).tintedFor(body),
        size: size,
      );
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.surfaceHi),
      clipBehavior: Clip.antiAlias,
      // Chips crop to head-and-shoulders. A whole body at 26 px is a smudge;
      // OverflowBox lets the figure paint at 2.4x and be clipped by the circle.
      child: OverflowBox(
        maxWidth: size * 2.4,
        maxHeight: size * 2.4,
        alignment: Alignment.topCenter,
        child: AvatarView(spec: s, size: size * 2.4, accent: accent, animated: false),
      ),
    );
  }
}

/// Head and shoulders of the body avatar, in a circle. The full figure is too
/// small to judge a face by; this is for checking skin, hair and beard.
class AvatarHead extends StatelessWidget {
  const AvatarHead({super.key, required this.spec, this.size = 120});

  final AvatarSpec spec;
  final double size;

  @override
  Widget build(BuildContext context) {
    // The head is the top seventh of the figure; this shows it with the neck
    // and the top of the shoulders.
    final figure = size * 3.6;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.surfaceHi),
      clipBehavior: Clip.antiAlias,
      child: OverflowBox(
        maxWidth: figure,
        maxHeight: figure,
        alignment: Alignment.topCenter,
        child: Transform.translate(
          offset: Offset(0, size * 0.02 - figure * 0.035),
          child: AvatarView(spec: spec, size: figure, animated: false),
        ),
      ),
    );
  }
}
