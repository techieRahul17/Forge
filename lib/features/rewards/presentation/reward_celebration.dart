import 'dart:math' as math;

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../data/models/achievement.dart';
import '../../../data/models/rewards.dart';
import '../../arena/presentation/game_widgets.dart';

/// Shows the "you earned something" moment.
///
/// Deliberately modal and deliberately brief: the reward loop only works if the
/// payout is impossible to miss, but a celebration you have to dismiss twice
/// stops being a reward.
Future<void> showRewardCelebration(BuildContext context, RewardGrant grant) {
  HapticFeedback.heavyImpact();
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.72),
    builder: (_) => _RewardDialog(grant: grant),
  );
}

class _RewardDialog extends StatefulWidget {
  const _RewardDialog({required this.grant});

  final RewardGrant grant;

  @override
  State<_RewardDialog> createState() => _RewardDialogState();
}

class _RewardDialogState extends State<_RewardDialog> {
  late final ConfettiController _confetti;

  @override
  void initState() {
    super.initState();
    _confetti = ConfettiController(duration: const Duration(seconds: 2))..play();
  }

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.grant;
    return Stack(
      alignment: Alignment.topCenter,
      children: [
        Center(
          child: Padding(
            padding: const EdgeInsets.all(Gap.xl),
            child: Material(
              color: AppColors.surfaceHi,
              borderRadius: Radii.rLg,
              child: Padding(
                padding: const EdgeInsets.all(Gap.xl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0.6, end: 1),
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 450),
                      curve: Curves.easeOutBack,
                      builder: (_, v, child) => Transform.scale(scale: v, child: child),
                      child: switch (g.arena) {
                        final a? => Medal.arena(a, size: 120),
                        null => Medal(
                          icon: g.badge?.icon ?? Icons.workspace_premium_rounded,
                          metal: g.badge?.tier.color ?? AppColors.lime,
                          size: 120,
                        ),
                      },
                    ),
                    Gap.h16,
                    Text(
                      g.arena != null ? 'You reached a new arena' : 'You earned a badge',
                      style: AppType.body(14, c: AppColors.textMid),
                    ),
                    Gap.h8,
                    Text(g.title, textAlign: TextAlign.center, style: AppType.display(32)),
                    Gap.h8,
                    Text(
                      g.detail,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    if (g.count > 0) ...[Gap.h24, Payout(g.kind, g.count, size: 17)],
                    Gap.h24,
                    GdButton(
                      label: 'Continue',
                      expanded: true,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        ConfettiWidget(
          confettiController: _confetti,
          blastDirection: math.pi / 2,
          emissionFrequency: 0.05,
          numberOfParticles: 14,
          gravity: 0.25,
          shouldLoop: false,
          colors: const [AppColors.lime, AppColors.pink, Colors.white],
        ),
      ],
    );
  }
}
