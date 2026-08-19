import 'dart:math' as math;

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../data/models/arena_tier.dart';
import '../../../data/models/rewards.dart';
import '../../arena/presentation/ladder_screen.dart';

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
    final isPromotion = g.arena != null;
    final accent = g.arena?.accent ??
        (g.kind == CheatKind.day ? AppColors.plasma : AppColors.ember);

    return Stack(
      alignment: Alignment.topCenter,
      children: [
        Center(
          child: Padding(
            padding: const EdgeInsets.all(Gap.xl),
            child: Container(
              padding: const EdgeInsets.all(Gap.xl),
              decoration: BoxDecoration(
                color: AppColors.surfaceHi,
                borderRadius: Radii.rLg,
                border: Border.all(color: accent.withValues(alpha: 0.5)),
                boxShadow: [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.28),
                    blurRadius: 48,
                    spreadRadius: -8,
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isPromotion)
                    ArenaBadge(arena: g.arena!, size: 96)
                  else
                    Container(
                      width: 84,
                      height: 84,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [
                            Color.lerp(accent, Colors.white, 0.25)!,
                            Color.lerp(accent, Colors.black, 0.25)!,
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: Icon(Icons.workspace_premium_rounded,
                          size: 42, color: AppColors.on(accent)),
                    ),
                  Gap.h16,
                  Text(
                    isPromotion ? 'PROMOTED' : 'BADGE UNLOCKED',
                    style: AppType.overline(c: AppColors.ink(accent)),
                  ),
                  Gap.h8,
                  Text(
                    g.title,
                    textAlign: TextAlign.center,
                    style: AppType.display(26, w: FontWeight.w800),
                  ),
                  Gap.h8,
                  Text(
                    g.detail,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  if (g.count > 0) ...[
                    Gap.h24,
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: Gap.lg, vertical: Gap.md),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.14),
                        borderRadius: Radii.rMd,
                        border: Border.all(color: accent.withValues(alpha: 0.35)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            g.kind == CheatKind.day
                                ? Icons.celebration_rounded
                                : Icons.local_pizza_rounded,
                            size: 20,
                            color: AppColors.ink(accent),
                          ),
                          Gap.w12,
                          Text(
                            '+${g.count} ${g.kind.label.toLowerCase()}'
                            '${g.count > 1 ? 's' : ''}',
                            style: AppType.body(15,
                                w: FontWeight.w800, c: AppColors.ink(accent)),
                          ),
                        ],
                      ),
                    ),
                  ],
                  Gap.h24,
                  GdButton(
                    label: 'Nice',
                    icon: Icons.check_rounded,
                    accent: accent,
                    expanded: true,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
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
          colors: [accent, AppColors.gold, AppColors.volt, Colors.white],
        ),
      ],
    );
  }
}
