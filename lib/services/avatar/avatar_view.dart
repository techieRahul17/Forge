import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models/user_profile.dart';
import '../../data/models/avatar.dart';
import 'avatar_painter.dart';
import 'gym_cartoons.dart';

/// Animated wrapper around [AvatarPainter].
///
/// Two animations run: a slow breathing pulse, and a tween whenever the [spec]
/// changes so the body visibly *morphs* after a weigh-in instead of snapping.
class AvatarView extends StatefulWidget {
  const AvatarView({
    super.key,
    required this.spec,
    this.size = 220,
    this.accent,
    this.showAura = true,
    this.animated = true,
  });

  final AvatarSpec spec;
  final double size;
  final Color? accent;
  final bool showAura;
  final bool animated;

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
    _breath = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );
    _morph = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
      value: 1,
    );
    if (widget.animated) _breath.repeat();
  }

  @override
  void didUpdateWidget(covariant AvatarView old) {
    super.didUpdateWidget(old);
    if (old.spec != widget.spec) {
      _from = _to.lerpTo(widget.spec, _morph.value);
      _to = widget.spec;
      _morph.forward(from: 0);
    }
    if (widget.animated && !_breath.isAnimating) {
      _breath.repeat();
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
        AvatarTier.rookie => AppColors.aqua,
        AvatarTier.grinder => AppColors.volt,
        AvatarTier.athlete => AppColors.ember,
        AvatarTier.beast => AppColors.plasma,
        AvatarTier.legend => AppColors.gold,
      };

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: Listenable.merge([_breath, _morph]),
        builder: (context, _) {
          final t = Curves.easeOutCubic.transform(_morph.value);
          return CustomPaint(
            painter: AvatarPainter(
              spec: _from.lerpTo(_to, t),
              accent: _accent,
              showAura: widget.showAura,
              pulse: widget.animated ? _breath.value : 0,
              // Below ~72 px the face and striations turn to mush; drop them
              // and let the silhouette do the work.
              detail: widget.size >= 72,
            ),
          );
        },
      ),
    );
  }
}

/// The user's face across the app: their chosen cartoon DP if they picked one,
/// otherwise the body avatar.
///
/// Every surface that shows "you" goes through this, so switching your DP in
/// the profile changes the home header, the leaderboard and the chat list at
/// once — no screen gets to decide for itself.
class ForgeAvatar extends StatelessWidget {
  const ForgeAvatar({
    super.key,
    required this.spec,
    this.dpId = '',
    this.size = 120,
    this.showAura = true,
    this.animated = true,
    this.accent,
  });

  final AvatarSpec? spec;
  final String dpId;
  final double size;
  final bool showAura;
  final bool animated;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final cartoon = GymCartoon.byId(dpId);
    if (cartoon != null) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.stroke, width: 2),
          boxShadow: showAura
              ? [
                  BoxShadow(
                    color: cartoon.bg.last.withValues(alpha: 0.4),
                    blurRadius: size * 0.25,
                  ),
                ]
              : null,
        ),
        clipBehavior: Clip.antiAlias,
        child: GymCartoonView(cartoon: cartoon, size: size),
      );
    }

    final s = spec;
    if (s == null) return SizedBox(width: size, height: size);
    return AvatarView(
      spec: s,
      size: size,
      showAura: showAura,
      animated: animated,
      accent: accent,
    );
  }
}

/// Small circular avatar used in leaderboards, story rings and chat lists.
///
/// Rivals have no real body data, so they are drawn from a deterministic
/// pseudo-random spec keyed on [seed] — same person, same silhouette, always.
class AvatarChip extends StatelessWidget {
  const AvatarChip({super.key, required this.seed, this.size = 44, this.accent});

  final int seed;
  final double size;
  final Color? accent;

  static AvatarSpec specForSeed(int seed) {
    double frac(int salt) => ((seed * 2654435761 + salt * 40503).abs() % 1000) / 1000;
    return AvatarSpec(
      shoulder: 0.45 + frac(1) * 0.45,
      waist: 0.15 + frac(2) * 0.5,
      muscle: 0.3 + frac(3) * 0.6,
      height: 0.3 + frac(4) * 0.5,
      tier: AvatarTier.values[(seed.abs() + 1) % AvatarTier.values.length],
      tierProgress: frac(5),
      sex: seed.isEven ? Sex.male : Sex.female,
      glow: 0.35,
      skinIndex: (frac(6) * AvatarLook.skins.length).floor(),
      hairIndex: (frac(7) * AvatarLook.hairs.length).floor(),
      hairStyle: (frac(8) * 6).floor(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.surfaceHi,
        border: Border.all(color: AppColors.stroke),
      ),
      clipBehavior: Clip.antiAlias,
      // Chips crop to head-and-shoulders. A whole body at 26 px is a smudge;
      // OverflowBox lets the figure paint at 2.4x and be clipped by the circle.
      child: OverflowBox(
        maxWidth: size * 2.4,
        maxHeight: size * 2.4,
        alignment: Alignment.topCenter,
        child: AvatarView(
          spec: specForSeed(seed),
          size: size * 2.4,
          accent: accent,
          showAura: false,
          animated: false,
        ),
      ),
    );
  }
}
