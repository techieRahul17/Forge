import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_x.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/ai_stream_sheet.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../core/widgets/gd_card.dart';
import '../../../core/widgets/gd_stats.dart';
import '../../../data/models/nutrition.dart';
import '../../coach/providers/coach_provider.dart';
import '../providers/diet_provider.dart';
import '../../../core/feedback/fx.dart';

/// The Healthify half: rings, meal slots, water, and a coach that knows what is
/// left in your budget.
class DietScreen extends ConsumerWidget {
  const DietScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dayKey = ref.watch(selectedDayProvider);
    final day = ref.watch(dietDayProvider);
    final summary = ref.watch(macroSummaryProvider);
    final date = DateTime.parse(dayKey);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            backgroundColor: AppColors.void0,
            title: const Text('Diet'),
            actions: [
              GdIconButton(
                icon: Icons.calendar_today_rounded,
                tooltip: 'Jump to today',
                onPressed: () => ref.read(selectedDayProvider.notifier).state = Dates.today(),
              ),
              Gap.w16,
            ],
          ),
          SliverToBoxAdapter(
            child: _DayPager(
              date: date,
              onShift: (delta) {
                final next = date.add(Duration(days: delta));
                if (next.isAfter(DateTime.now())) return;
                ref.read(selectedDayProvider.notifier).state = next.dayKey;
              },
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, 100),
            sliver: SliverList.list(
              children: [
                _SnapCard(slot: MealSlotX.at(DateTime.now())),
                Gap.h16,
                if (summary != null) ...[
                  _CalorieCard(summary: summary),
                  Gap.h16,
                  _MacroCard(summary: summary),
                  Gap.h16,
                  _WaterCard(
                    ml: summary.waterMl,
                    target: summary.waterTargetMl,
                    onAdd: (v) {
                      Fx.success();
                      ref.read(dietDayProvider.notifier).addWater(v);
                    },
                  ),
                  Gap.h24,
                ],
                for (final slot in MealSlot.values) ...[
                  _MealSection(
                    slot: slot,
                    day: day,
                    targetKcal: summary?.effectiveKcalTarget ?? 2000,
                  ),
                  Gap.h16,
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The quickest way to log: a photo of the plate, or a search.
class _SnapCard extends StatelessWidget {
  const _SnapCard({required this.slot});

  final MealSlot slot;

  @override
  Widget build(BuildContext context) => GdCard(
    fill: AppColors.lime,
    onTap: () => context.push(Routes.mealScan, extra: slot),
    child: Row(
      children: [
        const Icon(Icons.photo_camera_rounded, size: 34, color: AppColors.onAccent),
        Gap.w16,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Snap your ${slot.label.toLowerCase()}',
                style: AppType.display(22, c: AppColors.onAccent),
              ),
              const SizedBox(height: 2),
              Text(
                'A photo is enough. Calories and macros are worked out for you.',
                style: AppType.body(13.5, h: 1.35, c: AppColors.onAccent),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Search instead',
          onPressed: () => context.push(Routes.foodSearch, extra: slot),
          icon: const Icon(Icons.search_rounded, color: AppColors.onAccent),
        ),
      ],
    ),
  );
}

class _DayPager extends StatelessWidget {
  const _DayPager({required this.date, required this.onShift});

  final DateTime date;
  final ValueChanged<int> onShift;

  @override
  Widget build(BuildContext context) {
    final isToday = date.isSameDay(DateTime.now());
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.sm),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          GdIconButton(icon: Icons.chevron_left_rounded, onPressed: () => onShift(-1)),
          Expanded(
            child: Text(
              Dates.friendly(date),
              textAlign: TextAlign.center,
              style: AppType.display(17, w: FontWeight.w700),
            ),
          ),
          GdIconButton(
            icon: Icons.chevron_right_rounded,
            onPressed: isToday ? null : () => onShift(1),
          ),
        ],
      ),
    );
  }
}

class _CalorieCard extends StatelessWidget {
  const _CalorieCard({required this.summary});

  final MacroSummary summary;

  @override
  Widget build(BuildContext context) {
    final over = summary.kcalRemaining < 0;
    return GdCard(
      child: Row(
        children: [
          GdProgressRing(
            progress: summary.kcalProgress,
            size: 130,
            color: AppColors.pink,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(Fmt.int0(summary.kcal), style: AppType.metric(26)),
                Text('Kcal eaten', style: AppType.label()),
              ],
            ),
          ),
          Gap.w16,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Line('Target', '${Fmt.int0(summary.effectiveKcalTarget)} kcal'),
                Gap.h8,
                _Line(
                  'Burned in training',
                  '+${Fmt.int0(summary.burned)} kcal',
                  color: AppColors.limeInk,
                ),
                const Divider(height: Gap.xl),
                Text(over ? 'Over by' : 'Remaining', style: AppType.label()),
                Gap.h4,
                Text(
                  Fmt.kcal(summary.kcalRemaining.abs()),
                  style: AppType.metric(24, c: over ? AppColors.pinkInk : AppColors.limeInk),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value, {this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(label, style: Theme.of(context).textTheme.bodySmall)),
        Text(
          value,
          style: AppType.body(13, w: FontWeight.w700, c: color ?? AppColors.textHi),
        ),
      ],
    );
  }
}

class _MacroCard extends StatelessWidget {
  const _MacroCard({required this.summary});

  final MacroSummary summary;

  @override
  Widget build(BuildContext context) {
    return GdCard(
      child: Column(
        children: [
          GdMacroBar(
            label: 'Protein',
            value: summary.protein,
            target: summary.proteinTarget.toDouble(),
            color: AppColors.protein,
          ),
          Gap.h16,
          GdMacroBar(
            label: 'Carbs',
            value: summary.carbs,
            target: summary.effectiveCarbsTarget.toDouble(),
            color: AppColors.carbs,
          ),
          Gap.h16,
          GdMacroBar(
            label: 'Fat',
            value: summary.fat,
            target: summary.effectiveFatTarget.toDouble(),
            color: AppColors.fat,
          ),
        ],
      ),
    );
  }
}

class _WaterCard extends StatelessWidget {
  const _WaterCard({required this.ml, required this.target, required this.onAdd});

  final int ml;
  final int target;
  final ValueChanged<int> onAdd;

  @override
  Widget build(BuildContext context) {
    return GdCard(
      child: Row(
        children: [
          Icon(Icons.water_drop_rounded, color: AppColors.limeInk),
          Gap.w12,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${Fmt.water(ml)} of ${Fmt.water(target)}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Gap.h8,
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: target == 0 ? 0 : (ml / target).clamp(0, 1),
                    minHeight: 6,
                    backgroundColor: AppColors.stroke,
                    color: AppColors.lime,
                  ),
                ),
              ],
            ),
          ),
          Gap.w12,
          GdButton(
            label: '+250',
            style: GdButtonStyle.secondary,
            compact: true,
            onPressed: () => onAdd(250),
          ),
        ],
      ),
    );
  }
}

class _MealSection extends ConsumerWidget {
  const _MealSection({required this.slot, required this.day, required this.targetKcal});

  final MealSlot slot;
  final DietDay day;
  final int targetKcal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = day.forSlot(slot);
    final eaten = day.kcalForSlot(slot);
    final suggested = targetKcal * slot.share;

    return GdCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(slot.label, style: Theme.of(context).textTheme.titleLarge),
                    Text(
                      '${Fmt.int0(eaten)} of ~${Fmt.int0(suggested)} kcal',
                      style: AppType.label(),
                    ),
                  ],
                ),
              ),
              GdIconButton(
                icon: Icons.auto_awesome_rounded,
                tooltip: 'Ideas that fit your budget',
                accent: AppColors.pink,
                size: 34,
                onPressed: () => AiStreamSheet.show(
                  context,
                  title: '${slot.label} ideas',
                  stream: ref.read(coachOneShotProvider).mealIdeas(slot),
                ),
              ),
              Gap.w8,
              GdIconButton(
                icon: Icons.photo_camera_rounded,
                tooltip: 'Snap ${slot.label.toLowerCase()}',
                accent: AppColors.pink,
                size: 34,
                onPressed: () => context.push(Routes.mealScan, extra: slot),
              ),
              Gap.w8,
              GdIconButton(
                icon: Icons.add_rounded,
                tooltip: 'Search and add',
                accent: AppColors.pink,
                size: 34,
                onPressed: () => context.push(Routes.foodSearch, extra: slot),
              ),
            ],
          ),
          if (entries.isNotEmpty) ...[
            const Divider(height: Gap.xl),
            for (final e in entries)
              Dismissible(
                key: ValueKey(e.id),
                direction: DismissDirection.endToStart,
                onDismissed: (_) {
                  Fx.delete();
                  ref.read(dietDayProvider.notifier).remove(e.id);
                },
                background: Container(
                  alignment: Alignment.centerRight,
                  color: AppColors.tint(AppColors.pink),
                  child: Padding(
                    padding: const EdgeInsets.only(right: Gap.lg),
                    child: Icon(Icons.delete_outline_rounded, color: AppColors.pinkInk),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: Gap.sm),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(e.name, style: Theme.of(context).textTheme.bodyLarge),
                            Text(
                              '${e.grams.round()} g, P ${e.proteinG.round()} '
                              'C ${e.carbsG.round()} F ${e.fatG.round()}',
                              style: AppType.label(),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        Fmt.int0(e.kcal),
                        style: AppType.body(14, w: FontWeight.w800, c: AppColors.pinkInk),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
