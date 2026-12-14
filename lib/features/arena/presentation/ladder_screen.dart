import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../core/widgets/gd_card.dart';
import '../../../core/widgets/gd_stats.dart';
import '../../../data/models/arena_tier.dart';
import '../../../data/models/rewards.dart';
import '../../rewards/providers/rewards_provider.dart';
import 'game_widgets.dart';

/// The climb, top arena first, so you read it the way you move: upwards.
class LadderScreen extends ConsumerWidget {
  const LadderScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final standing = ref.watch(ladderStandingProvider);
    final sources = ref.watch(trophyBreakdownProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('The ladder')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.huge),
        children: [
          ArenaBanner(standing: standing),
          Gap.h32,
          const GdSectionHeader(
            title: 'Arenas',
            subtitle: 'Each one pays cheat days the first time you reach it',
          ),
          for (final arena in ForgeArena.values.reversed) _Rung(arena: arena, standing: standing),
          Gap.h24,
          const GdSectionHeader(
            title: 'Where your trophies come from',
            subtitle: 'A broken streak or a week low on protein takes some back',
          ),
          GdCard(
            child: Column(
              children: [
                for (final s in sources) ...[
                  Row(
                    children: [
                      Icon(s.icon, size: 20, color: AppColors.textMid),
                      Gap.w12,
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s.label, style: AppType.body(15, w: FontWeight.w600)),
                            Text(s.rule, style: AppType.label()),
                          ],
                        ),
                      ),
                      Text(
                        Fmt.int0(s.points),
                        style: AppType.metric(
                          18,
                          c: s.points > 0 ? AppColors.textHi : AppColors.textLow,
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: Gap.xl),
                ],
                Row(
                  children: [
                    Expanded(
                      child: Text('Total', style: AppType.body(15, w: FontWeight.w800)),
                    ),
                    Trophies(standing.trophies),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Your rank: arena, trophies, and how far to the next one.
class ArenaBanner extends StatelessWidget {
  const ArenaBanner({super.key, required this.standing, this.onTap});

  final LadderStanding standing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final next = standing.next;
    return GdCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Medal.arena(standing.arena, size: 76),
              Gap.w16,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(standing.arena.label, style: AppType.display(28, h: 1)),
                    Gap.h8,
                    Trophies(standing.trophies, size: 24),
                  ],
                ),
              ),
              if (onTap != null) Icon(Icons.chevron_right_rounded, color: AppColors.textLow),
            ],
          ),
          Gap.h16,
          GameBar(standing.progress),
          Gap.h8,
          if (next == null)
            Text('Top of the ladder', style: AppType.body(14, w: FontWeight.w600))
          else
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${Fmt.int0(standing.toNext)} to ${next.label}',
                    style: AppType.body(14, w: FontWeight.w600),
                  ),
                ),
                // Already paid if you have been there before.
                if (next.cheatDayReward > 0 && next.index > standing.best.index)
                  Payout(CheatKind.day, next.cheatDayReward),
              ],
            ),
        ],
      ),
    );
  }
}

class _Rung extends StatelessWidget {
  const _Rung({required this.arena, required this.standing});

  final ForgeArena arena;
  final LadderStanding standing;

  @override
  Widget build(BuildContext context) {
    final here = arena == standing.arena;
    final reached = arena.index <= standing.arena.index;
    final before = !reached && arena.index <= standing.best.index;
    final paid = arena.index <= standing.best.index;
    final line = reached ? AppColors.limeInk : AppColors.stroke;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 56,
            child: Column(
              children: [
                Expanded(
                  child: arena.isTop
                      ? const SizedBox()
                      : Container(
                          width: 3,
                          // Lime only where you have climbed.
                          color: arena.index < standing.arena.index
                              ? AppColors.limeInk
                              : AppColors.stroke,
                        ),
                ),
                Medal.arena(
                  arena,
                  size: 52,
                  earned: reached,
                  progress: arena == standing.next ? standing.progress : 0,
                ),
                Expanded(
                  child: arena.index == 0 ? const SizedBox() : Container(width: 3, color: line),
                ),
              ],
            ),
          ),
          Gap.w16,
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: Gap.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Wrap(
                    spacing: Gap.sm,
                    runSpacing: Gap.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        arena.label,
                        style: AppType.display(
                          20,
                          c: reached ? AppColors.textHi : AppColors.textMid,
                        ),
                      ),
                      if (here) const GdBadge('You', solid: true),
                      if (before) const GdBadge('Reached before'),
                    ],
                  ),
                  Gap.h4,
                  Text(
                    reached ? arena.blurb : '${Fmt.int0(arena.gate)} trophies',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (!paid && arena.cheatDayReward > 0) ...[
                    Gap.h4,
                    Payout(CheatKind.day, arena.cheatDayReward),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
