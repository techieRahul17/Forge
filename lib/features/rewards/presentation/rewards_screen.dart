import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_x.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../core/widgets/gd_card.dart';
import '../../../core/widgets/gd_stats.dart';
import '../../../data/models/achievement.dart';
import '../../../data/models/rewards.dart';
import '../providers/rewards_provider.dart';

/// Badges earned and cheats banked.
///
/// The two live together on purpose: a badge is only motivating if you can see
/// what it paid out, and a cheat meal only feels earned if you can see what
/// bought it.
class RewardsScreen extends ConsumerWidget {
  const RewardsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unlocked = ref.watch(unlockedCountProvider);

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Rewards'),
          bottom: TabBar(
            indicatorColor: AppColors.goldInk,
            indicatorSize: TabBarIndicatorSize.label,
            labelColor: AppColors.goldInk,
            unselectedLabelColor: AppColors.textLow,
            tabs: [
              Tab(text: 'Badges  $unlocked/${Achievement.catalog.length}'),
              const Tab(text: 'Cheats'),
            ],
          ),
        ),
        body: const TabBarView(children: [_BadgesTab(), _CheatsTab()]),
      ),
    );
  }
}

// ------------------------------------------------------------------ badges

class _BadgesTab extends ConsumerWidget {
  const _BadgesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(achievementsProvider);
    final unlocked = all.where((a) => a.unlocked).toList();
    final locked = all.where((a) => !a.unlocked).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.lg, Gap.lg, Gap.xxl),
      children: [
        if (unlocked.isNotEmpty) ...[
          const GdSectionHeader(title: 'Earned'),
          for (final p in unlocked) ...[_BadgeTile(progress: p), Gap.h8],
          Gap.h24,
        ],
        GdSectionHeader(
          title: 'In progress',
          subtitle: locked.isEmpty ? 'Every badge is yours' : 'Closest first',
        ),
        for (final p in locked) ...[_BadgeTile(progress: p), Gap.h8],
      ],
    );
  }
}

class _BadgeTile extends StatelessWidget {
  const _BadgeTile({required this.progress});

  final AchieveProgress progress;

  @override
  Widget build(BuildContext context) {
    final a = progress.achievement;
    final tint = a.tier.color;
    final on = progress.unlocked;

    return GdCard(
      accent: on ? tint : null,
      padding: const EdgeInsets.all(Gap.md),
      child: Row(
        children: [
          _Medal(achievement: a, unlocked: on, fraction: progress.fraction),
          Gap.w12,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(a.title,
                          style: Theme.of(context).textTheme.titleMedium,
                          overflow: TextOverflow.ellipsis),
                    ),
                    Gap.w8,
                    Text(a.tier.label.toUpperCase(),
                        style: AppType.body(9,
                            w: FontWeight.w800, c: AppColors.ink(tint))),
                  ],
                ),
                const SizedBox(height: 2),
                Text(a.description,
                    style: Theme.of(context).textTheme.bodySmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
                Gap.h8,
                if (on)
                  Row(
                    children: [
                      Icon(Icons.check_circle_rounded, size: 13, color: AppColors.ink(tint)),
                      Gap.w4,
                      Text(
                        'Unlocked ${Dates.relative(progress.unlockedAt!)} '
                        '· +${a.tier.cheatMeals} cheat meal${a.tier.cheatMeals > 1 ? 's' : ''}',
                        style: AppType.body(11.5, w: FontWeight.w600, c: AppColors.ink(tint)),
                      ),
                    ],
                  )
                else
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LayoutBuilder(
                          builder: (context, c) => Stack(
                            children: [
                              Container(height: 5, color: AppColors.stroke),
                              Container(
                                height: 5,
                                width: c.maxWidth * progress.fraction,
                                color: tint,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${_short(progress.value)} / ${_short(a.goal)}',
                        style: AppType.body(11, w: FontWeight.w600, c: AppColors.textLow),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _short(double v) {
    if (v >= 1000000) return '${(v / 1000000).toStringAsFixed(1)}M';
    if (v >= 1000) return '${(v / 1000).toStringAsFixed(v >= 10000 ? 0 : 1)}k';
    return v.round().toString();
  }
}

/// Circular medal — a ring that fills as you approach, solid once earned.
class _Medal extends StatelessWidget {
  const _Medal({
    required this.achievement,
    required this.unlocked,
    required this.fraction,
  });

  final Achievement achievement;
  final bool unlocked;
  final double fraction;

  @override
  Widget build(BuildContext context) {
    final tint = achievement.tier.color;
    return SizedBox(
      width: 48,
      height: 48,
      child: Stack(
        alignment: Alignment.center,
        children: [
          GdProgressRing(
            progress: unlocked ? 1 : fraction,
            size: 48,
            strokeWidth: 3.5,
            color: unlocked ? tint : tint.withValues(alpha: 0.7),
          ),
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: unlocked
                  ? LinearGradient(
                      colors: [
                        Color.lerp(tint, Colors.white, 0.30)!,
                        Color.lerp(tint, Colors.black, 0.20)!,
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    )
                  : null,
              color: unlocked ? null : AppColors.surfaceHi,
            ),
            child: Icon(
              unlocked ? achievement.icon : Icons.lock_rounded,
              size: 17,
              color: unlocked ? AppColors.on(tint) : AppColors.textLow,
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ cheats

class _CheatsTab extends ConsumerWidget {
  const _CheatsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rewards = ref.watch(rewardsProvider);
    final today = Dates.today();
    final activeToday = rewards.activeOn(today);
    final spentToday = rewards.spentOn(today);
    final history = rewards.tokens.where((t) => t.used).toList()
      ..sort((a, b) => b.usedOnDayKey!.compareTo(a.usedOnDayKey!));

    Future<void> spend(CheatKind kind) async {
      final ok = await ref.read(rewardsProvider.notifier).spend(kind, today);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ok
            ? '${kind.label} applied to today. Enjoy it.'
            : 'No ${kind.label.toLowerCase()}s banked yet — go earn one.'),
      ));
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.lg, Gap.lg, Gap.xxl),
      children: [
        Row(
          children: [
            Expanded(
              child: _WalletCard(
                kind: CheatKind.meal,
                count: rewards.meals,
                accent: AppColors.ember,
                icon: Icons.local_pizza_rounded,
                onUse: rewards.meals > 0 ? () => spend(CheatKind.meal) : null,
              ),
            ),
            Gap.w12,
            Expanded(
              child: _WalletCard(
                kind: CheatKind.day,
                count: rewards.days,
                accent: AppColors.plasma,
                icon: Icons.celebration_rounded,
                onUse: rewards.days > 0 ? () => spend(CheatKind.day) : null,
              ),
            ),
          ],
        ),
        Gap.h16,

        if (activeToday != null)
          GdCard(
            accent: activeToday == CheatKind.day ? AppColors.plasma : AppColors.ember,
            child: Row(
              children: [
                Icon(
                  activeToday == CheatKind.day
                      ? Icons.celebration_rounded
                      : Icons.local_pizza_rounded,
                  color: activeToday == CheatKind.day
                      ? AppColors.plasmaInk
                      : AppColors.emberInk,
                ),
                Gap.w12,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${activeToday.label} active today',
                          style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 2),
                      Text(
                        activeToday == CheatKind.day
                            ? 'Your calorie target is up 40% for the whole day.'
                            : 'You have an extra ${CheatKind.meal.bonusKcal.round()} kcal today.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (spentToday.isNotEmpty)
                  GdIconButton(
                    icon: Icons.undo_rounded,
                    tooltip: 'Put it back',
                    onPressed: () => ref
                        .read(rewardsProvider.notifier)
                        .refund(spentToday.last.id),
                  ),
              ],
            ),
          )
        else
          GdCard(
            child: Row(
              children: [
                Icon(Icons.info_outline_rounded, size: 18, color: AppColors.textMid),
                Gap.w12,
                Expanded(
                  child: Text(
                    'Badges pay out cheat meals. Arena promotions pay out cheat days. '
                    'Spend one and today\'s targets loosen automatically — protein stays put.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),

        Gap.h24,
        const GdSectionHeader(title: 'Banked'),
        if (rewards.available.isEmpty)
          const GdEmptyState(
            icon: Icons.card_giftcard_rounded,
            title: 'Wallet is empty',
            message: 'Unlock a badge or climb an arena and rewards land here.',
          )
        else
          for (final t in rewards.available) ...[_TokenRow(token: t), Gap.h8],

        if (history.isNotEmpty) ...[
          Gap.h24,
          const GdSectionHeader(title: 'Spent'),
          for (final t in history.take(15)) ...[
            Opacity(opacity: 0.6, child: _TokenRow(token: t)),
            Gap.h8,
          ],
        ],
      ],
    );
  }
}

class _WalletCard extends StatelessWidget {
  const _WalletCard({
    required this.kind,
    required this.count,
    required this.accent,
    required this.icon,
    this.onUse,
  });

  final CheatKind kind;
  final int count;
  final Color accent;
  final IconData icon;
  final VoidCallback? onUse;

  @override
  Widget build(BuildContext context) {
    return GdCard(
      accent: count > 0 ? accent : null,
      padding: const EdgeInsets.all(Gap.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: AppColors.ink(accent)),
              Gap.w8,
              Expanded(
                child: Text('${kind.label}s'.toUpperCase(),
                    style: AppType.overline(), maxLines: 1),
              ),
            ],
          ),
          Gap.h12,
          Text('$count', style: AppType.metric(30, c: AppColors.ink(accent))),
          Gap.h12,
          GdButton(
            label: 'Use today',
            icon: Icons.check_rounded,
            style: GdButtonStyle.tonal,
            accent: accent,
            compact: true,
            expanded: true,
            onPressed: onUse,
          ),
        ],
      ),
    );
  }
}

class _TokenRow extends StatelessWidget {
  const _TokenRow({required this.token});

  final CheatToken token;

  @override
  Widget build(BuildContext context) {
    final accent = token.kind == CheatKind.day ? AppColors.plasma : AppColors.ember;
    return GdCard(
      padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: Gap.sm + 2),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: Radii.rSm,
            ),
            child: Icon(
              token.kind == CheatKind.day
                  ? Icons.celebration_rounded
                  : Icons.local_pizza_rounded,
              size: 17,
              color: AppColors.ink(accent),
            ),
          ),
          Gap.w12,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(token.kind.label,
                    style: AppType.body(13.5, w: FontWeight.w700)),
                const SizedBox(height: 1),
                Text(
                  token.used
                      ? 'Spent on ${Dates.friendly(DateTime.parse(token.usedOnDayKey!))}'
                      : 'From ${token.reason}',
                  style: Theme.of(context).textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Text(Dates.relative(token.earnedAt), style: AppType.overline()),
        ],
      ),
    );
  }
}
