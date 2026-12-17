import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_x.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../core/widgets/gd_card.dart';
import '../../../core/widgets/gd_stats.dart';
import '../../../data/models/achievement.dart';
import '../../../data/models/rewards.dart';
import '../../arena/presentation/game_widgets.dart';
import '../providers/rewards_provider.dart';
import '../../../core/feedback/fx.dart';

/// Badges earned and the cheats they paid for.
class RewardsScreen extends ConsumerWidget {
  const RewardsScreen({super.key, this.cheats = false});

  /// Opens on the cheats tab.
  final bool cheats;

  @override
  Widget build(BuildContext context, WidgetRef ref) => DefaultTabController(
    length: 2,
    initialIndex: cheats ? 1 : 0,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Rewards'),
        bottom: const TabBar(
          tabs: [
            Tab(text: 'Badges'),
            Tab(text: 'Cheats'),
          ],
        ),
      ),
      body: const TabBarView(children: [_BadgesTab(), _CheatsTab()]),
    ),
  );
}

// ------------------------------------------------------------------ badges

class _BadgesTab extends ConsumerWidget {
  const _BadgesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(achievementsProvider);
    final closest = all.where((a) => !a.unlocked).take(3).toList();
    final earned = all.length - all.where((a) => !a.unlocked).length;
    final byId = {for (final p in all) p.achievement.id: p};

    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.xl, Gap.lg, Gap.huge),
      children: [
        Text.rich(
          TextSpan(
            text: '$earned',
            style: AppType.metric(44, c: AppColors.limeInk),
            children: [
              TextSpan(
                text: '  of ${all.length} badges',
                style: AppType.body(16, c: AppColors.textMid),
              ),
            ],
          ),
        ),
        Gap.h12,
        GameBar(earned / all.length),
        if (closest.isNotEmpty) ...[
          Gap.h32,
          const GdSectionHeader(title: 'Closest'),
          for (final p in closest) ...[_ClosestRow(p), Gap.h8],
        ],
        // The whole cabinet, in catalogue order, so a badge never moves.
        for (final g in BadgeGroup.values) ...[
          Gap.h32,
          GdSectionHeader(title: g.label),
          ResponsiveGrid(
            minTileWidth: 96,
            children: [
              for (final a in Achievement.catalog)
                if (a.metric.group == g) _Cabinet(byId[a.id]!),
            ],
          ),
        ],
      ],
    );
  }
}

String _count(AchieveProgress p) =>
    '${Fmt.compact(p.value.clamp(0, p.achievement.goal).toDouble())}'
    ' of ${Fmt.compact(p.achievement.goal)}';

class _ClosestRow extends StatelessWidget {
  const _ClosestRow(this.progress);

  final AchieveProgress progress;

  @override
  Widget build(BuildContext context) {
    final a = progress.achievement;
    return GdCard(
      onTap: () => _showBadge(context, progress),
      padding: const EdgeInsets.all(Gap.md),
      child: Row(
        children: [
          Medal.badge(progress, size: 52),
          Gap.w16,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(a.title, style: Theme.of(context).textTheme.titleMedium),
                Text(a.description, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          Gap.w12,
          Text(_count(progress), style: AppType.body(13, w: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _Cabinet extends StatelessWidget {
  const _Cabinet(this.progress);

  final AchieveProgress progress;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: Radii.rMd,
    onTap: () => _showBadge(context, progress),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: Gap.sm),
      child: Column(
        children: [
          Medal.badge(progress, size: 68),
          Gap.h8,
          Text(
            progress.achievement.title,
            maxLines: 2,
            textAlign: TextAlign.center,
            style: AppType.body(
              13,
              h: 1.2,
              w: FontWeight.w600,
              c: progress.unlocked ? AppColors.textHi : AppColors.textMid,
            ),
          ),
        ],
      ),
    ),
  );
}

void _showBadge(BuildContext context, AchieveProgress p) {
  final a = p.achievement;
  showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(Gap.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(width: double.infinity),
            Medal.badge(p, size: 112),
            Gap.h16,
            Text(a.title, textAlign: TextAlign.center, style: AppType.display(28)),
            Gap.h4,
            Text(
              a.description,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            Gap.h24,
            if (p.unlocked)
              Text(
                'Earned ${Dates.relative(p.unlockedAt!)}',
                style: AppType.body(14, w: FontWeight.w700, c: AppColors.limeInk),
              )
            else ...[
              GameBar(p.fraction),
              Gap.h8,
              Text(_count(p), style: AppType.body(14, w: FontWeight.w700)),
            ],
            Gap.h16,
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('${a.tier.label} badge, pays  ', style: AppType.label()),
                Payout(CheatKind.meal, a.tier.cheatMeals),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

// ------------------------------------------------------------------ cheats

class _CheatsTab extends ConsumerWidget {
  const _CheatsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rewards = ref.watch(rewardsProvider);
    final today = Dates.today();
    final active = rewards.activeOn(today);
    final spentToday = rewards.spentOn(today);
    final history = rewards.tokens.where((t) => t.used).toList()
      ..sort((a, b) => b.usedOnDayKey!.compareTo(a.usedOnDayKey!));

    Future<void> spend(CheatKind kind) async {
      final ok = await ref.read(rewardsProvider.notifier).spend(kind, today);
      if (!ok || !context.mounted) return;
      Fx.success();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('${kind.label} added to today')));
    }

    Widget wallet(CheatKind kind, int count) => Expanded(
      child: GdCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(kind.icon, size: 28, color: AppColors.pinkInk),
            Gap.h12,
            Text('$count', style: AppType.metric(40)),
            Text('${kind.label}${count == 1 ? '' : 's'}', style: AppType.body(14)),
            Gap.h4,
            Text(
              kind == CheatKind.meal
                  ? '${kind.bonusKcal.round()} kcal extra'
                  : '${((kind.targetMultiplier - 1) * 100).round()}% more, all day',
              style: AppType.label(),
            ),
            Gap.h16,
            GdButton(
              label: 'Use today',
              accent: AppColors.pink,
              compact: true,
              expanded: true,
              onPressed: count > 0 ? () => spend(kind) : null,
            ),
          ],
        ),
      ),
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.xl, Gap.lg, Gap.huge),
      children: [
        if (active != null) ...[
          GdCard(
            fill: AppColors.pink,
            child: Row(
              children: [
                Icon(active.icon, color: AppColors.onAccent, size: 28),
                Gap.w16,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${active.label} on today',
                        style: AppType.display(20, c: AppColors.onAccent),
                      ),
                      Text(
                        active == CheatKind.day
                            ? 'Calories are up 40%. Protein stays the same.'
                            : 'You have '
                                  '${(spentToday.length * CheatKind.meal.bonusKcal).round()} kcal '
                                  'extra. Protein stays the same.',
                        style: AppType.body(14, h: 1.35, c: AppColors.onAccent),
                      ),
                    ],
                  ),
                ),
                if (spentToday.isNotEmpty)
                  TextButton(
                    onPressed: () => ref.read(rewardsProvider.notifier).refund(spentToday.last.id),
                    child: Text(
                      'Undo',
                      style: AppType.body(14, w: FontWeight.w800, c: AppColors.onAccent),
                    ),
                  ),
              ],
            ),
          ),
          Gap.h12,
        ],
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              wallet(CheatKind.meal, rewards.meals),
              Gap.w12,
              wallet(CheatKind.day, rewards.days),
            ],
          ),
        ),
        Gap.h16,
        Text(
          'Badges pay cheat meals. New arenas pay cheat days. Using one raises that day\'s '
          'calorie target and leaves protein alone.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (rewards.available.isNotEmpty) ...[
          Gap.h32,
          const GdSectionHeader(title: 'Banked'),
          for (final t in rewards.available.reversed) _TokenRow(token: t),
        ],
        if (history.isNotEmpty) ...[
          Gap.h32,
          const GdSectionHeader(title: 'Used'),
          for (final t in history.take(15)) _TokenRow(token: t),
        ],
      ],
    );
  }
}

class _TokenRow extends StatelessWidget {
  const _TokenRow({required this.token});

  final CheatToken token;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: Gap.sm),
    child: Row(
      children: [
        Icon(token.kind.icon, size: 22, color: token.used ? AppColors.textLow : AppColors.pinkInk),
        Gap.w16,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(token.kind.label, style: AppType.body(15, w: FontWeight.w600)),
              Text(token.reason, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
        Gap.w12,
        Text(
          token.used
              ? Dates.friendly(DateTime.parse(token.usedOnDayKey!))
              : Dates.relative(token.earnedAt),
          style: AppType.label(),
        ),
      ],
    ),
  );
}
