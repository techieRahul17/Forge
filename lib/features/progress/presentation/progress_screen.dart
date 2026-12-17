import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../core/widgets/gd_card.dart';
import '../../../core/widgets/gd_stats.dart';
import '../../../data/models/exercise.dart';
import '../../../data/models/progress.dart';
import '../../../services/avatar/avatar_view.dart';
import '../../diet/providers/diet_provider.dart';
import '../../profile/providers/profile_provider.dart';
import '../../social/providers/social_provider.dart';
import '../../workout/providers/workout_provider.dart';
import '../providers/progress_provider.dart';
import '../../../core/feedback/fx.dart';

/// Day-to-day progress: weight trend, training volume, calories in vs out, and
/// the muscle-group balance for the week.
class ProgressScreen extends ConsumerWidget {
  const ProgressScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    if (profile == null) return const SizedBox.shrink();

    final spec = ref.watch(avatarSpecProvider);
    final stats = ref.watch(lifetimeStatsProvider);
    final latest = ref.watch(latestBodyLogProvider);
    final delta = ref.watch(weightDeltaProvider);
    final weight = ref.watch(weightSeriesProvider(90));
    final volume = ref.watch(volumeSeriesProvider(30));
    final burn = ref.watch(burnSeriesProvider(14));
    final eaten = ref.watch(kcalSeriesProvider(14));
    final split = ref.watch(muscleSplitProvider);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            backgroundColor: AppColors.void0,
            title: const Text('Progress'),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, 100),
            sliver: SliverList.list(
              children: [
                if (spec != null)
                  GdCard(
                    onTap: () => context.push(Routes.body),
                    child: Row(
                      children: [
                        AvatarView(spec: spec, size: 170, aspect: 0.5),
                        Gap.w16,
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Current', style: AppType.label()),
                              Gap.h4,
                              Text(
                                Fmt.weight(latest?.weightKg ?? profile.weightKg),
                                style: AppType.metric(30, c: AppColors.textHi),
                              ),
                              Gap.h8,
                              if (delta != null)
                                Text(
                                  '${Fmt.signed(delta)} kg in 30 days',
                                  style: AppType.body(
                                    13,
                                    w: FontWeight.w700,
                                    c: delta <= 0 ? AppColors.limeInk : AppColors.pinkInk,
                                  ),
                                )
                              else
                                Text(
                                  'Log a second weigh-in to see the trend',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              if (profile.targetWeightKg != null) ...[
                                Gap.h4,
                                Text(
                                  'Target ${Fmt.weight(profile.targetWeightKg!)}',
                                  style: AppType.label(),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                Gap.h12,
                GdButton(
                  label: 'Log a weigh-in',
                  icon: Icons.monitor_weight_rounded,
                  expanded: true,
                  accent: AppColors.lime,
                  onPressed: () => _weighInSheet(context, ref, profile.weightKg),
                ),
                Gap.h24,

                const GdSectionHeader(title: 'Body weight', subtitle: 'Last 90 days of weigh-ins'),
                _LineChartCard(
                  points: weight,
                  color: AppColors.lime,
                  emptyMessage: 'Weigh in a few times and the trend appears here.',
                  unit: 'kg',
                ),
                Gap.h24,

                const GdSectionHeader(
                  title: 'Training volume',
                  subtitle: 'Daily kg moved, last 30 days',
                ),
                _BarChartCard(points: volume, color: AppColors.lime, unit: 'kg'),
                Gap.h24,

                const GdSectionHeader(
                  title: 'Energy balance',
                  subtitle: 'Eaten vs burned in training',
                ),
                _DualLineCard(eaten: eaten, burned: burn),
                Gap.h24,

                const GdSectionHeader(
                  title: 'Weekly balance',
                  subtitle: 'Sets per muscle group, last 7 days',
                ),
                _SplitCard(split: split),
                Gap.h24,

                const GdSectionHeader(title: 'Milestones'),
                Row(
                  children: [
                    Expanded(
                      child: GdStatTile(
                        label: 'Longest streak',
                        value: '${stats.longestStreak}',
                        unit: 'days',
                        accent: AppColors.pink,
                        dense: true,
                      ),
                    ),
                    Gap.w12,
                    Expanded(
                      child: GdStatTile(
                        label: 'Total reps',
                        value: Fmt.compact(stats.totalReps),
                        accent: AppColors.pink,
                        dense: true,
                      ),
                    ),
                  ],
                ),
                Gap.h12,
                Row(
                  children: [
                    Expanded(
                      child: GdStatTile(
                        label: 'Time training',
                        value: '${(stats.totalMinutes / 60).round()}',
                        unit: 'hours',
                        accent: AppColors.lime,
                        dense: true,
                      ),
                    ),
                    Gap.w12,
                    Expanded(
                      child: GdStatTile(
                        label: 'Burgers burned',
                        value: Fmt.dec1(stats.burgersBurned),
                        accent: AppColors.pink,
                        dense: true,
                      ),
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

  void _weighInSheet(BuildContext context, WidgetRef ref, double current) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _WeighInSheet(
        initial: ref.read(latestBodyLogProvider)?.weightKg ?? current,
        initialBodyFat: ref.read(latestBodyLogProvider)?.bodyFatPct,
        onSave: (kg, bf, share) async {
          await ref.read(bodyLogsProvider.notifier).record(weightKg: kg, bodyFatPct: bf);
          Fx.success();
          await ref
              .read(profileProvider.notifier)
              .update((p) => p.copyWith(weightKg: kg, bodyFatPct: bf));
          if (share) {
            final delta = ref.read(weightDeltaProvider) ?? 0;
            await ref
                .read(storiesProvider.notifier)
                .shareWeighIn(delta, 4, ref.read(profileProvider)?.name ?? 'You');
          }
          if (context.mounted) Navigator.of(context).pop();
        },
      ),
    );
  }
}

// ----------------------------------------------------------------- charts

class _LineChartCard extends StatelessWidget {
  const _LineChartCard({
    required this.points,
    required this.color,
    required this.emptyMessage,
    required this.unit,
  });

  final List<ChartPoint> points;
  final Color color;
  final String emptyMessage;
  final String unit;

  @override
  Widget build(BuildContext context) {
    if (points.length < 2) {
      return GdCard(
        child: SizedBox(
          height: 120,
          child: Center(
            child: Text(
              emptyMessage,
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    final values = points.map((p) => p.y).toList();
    final min = values.reduce((a, b) => a < b ? a : b);
    final max = values.reduce((a, b) => a > b ? a : b);
    final pad = ((max - min).abs() * 0.2).clamp(0.5, 50).toDouble();

    return GdCard(
      child: SizedBox(
        height: 180,
        child: LineChart(
          LineChartData(
            minY: min - pad,
            maxY: max + pad,
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              getDrawingHorizontalLine: (_) => FlLine(color: AppColors.stroke, strokeWidth: 1),
            ),
            titlesData: FlTitlesData(
              rightTitles: const AxisTitles(),
              topTitles: const AxisTitles(),
              bottomTitles: const AxisTitles(),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 40,
                  getTitlesWidget: (v, _) =>
                      Text('${v.round()}$unit', style: AppType.body(10, c: AppColors.textLow)),
                ),
              ),
            ),
            borderData: FlBorderData(show: false),
            lineBarsData: [
              LineChartBarData(
                spots: [for (final p in points) FlSpot(p.x, p.y)],
                isCurved: true,
                curveSmoothness: 0.28,
                color: color,
                barWidth: 3,
                dotData: FlDotData(
                  show: points.length <= 20,
                  getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                    radius: 3,
                    color: color,
                    strokeColor: AppColors.void0,
                    strokeWidth: 2,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BarChartCard extends StatelessWidget {
  const _BarChartCard({required this.points, required this.color, required this.unit});

  final List<ChartPoint> points;
  final Color color;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final max = points.isEmpty ? 1.0 : points.map((p) => p.y).reduce((a, b) => a > b ? a : b);

    if (max <= 0) {
      return GdCard(
        child: SizedBox(
          height: 120,
          child: Center(
            child: Text(
              'No sessions logged in this window.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ),
      );
    }

    return GdCard(
      child: SizedBox(
        height: 170,
        child: BarChart(
          BarChartData(
            maxY: max * 1.15,
            gridData: const FlGridData(show: false),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              rightTitles: const AxisTitles(),
              topTitles: const AxisTitles(),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 42,
                  getTitlesWidget: (v, _) =>
                      Text(Fmt.compact(v), style: AppType.body(10, c: AppColors.textLow)),
                ),
              ),
              bottomTitles: const AxisTitles(),
            ),
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                getTooltipColor: (_) => AppColors.surfaceHi,
                getTooltipItem: (group, _, rod, _) => BarTooltipItem(
                  '${Fmt.compact(rod.toY)} $unit',
                  AppType.body(12, w: FontWeight.w700, c: AppColors.textHi),
                ),
              ),
            ),
            barGroups: [
              for (final p in points)
                BarChartGroupData(
                  x: p.x.round(),
                  barRods: [
                    BarChartRodData(
                      toY: p.y,
                      width: 6,
                      borderRadius: BorderRadius.circular(3),
                      color: color,
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DualLineCard extends StatelessWidget {
  const _DualLineCard({required this.eaten, required this.burned});

  final List<ChartPoint> eaten;
  final List<ChartPoint> burned;

  @override
  Widget build(BuildContext context) {
    final all = [...eaten.map((p) => p.y), ...burned.map((p) => p.y)];
    final max = all.isEmpty ? 1.0 : all.reduce((a, b) => a > b ? a : b);

    return GdCard(
      child: Column(
        children: [
          SizedBox(
            height: 170,
            child: LineChart(
              LineChartData(
                minY: 0,
                maxY: max * 1.2 + 100,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (_) => FlLine(color: AppColors.stroke, strokeWidth: 1),
                ),
                titlesData: FlTitlesData(
                  rightTitles: const AxisTitles(),
                  topTitles: const AxisTitles(),
                  bottomTitles: const AxisTitles(),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 40,
                      getTitlesWidget: (v, _) =>
                          Text(Fmt.compact(v), style: AppType.body(10, c: AppColors.textLow)),
                    ),
                  ),
                ),
                borderData: FlBorderData(show: false),
                lineBarsData: [_series(eaten, AppColors.pink), _series(burned, AppColors.lime)],
              ),
            ),
          ),
          Gap.h12,
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: const [
              _Legend(color: AppColors.pink, label: 'Eaten'),
              Gap.w24,
              _Legend(color: AppColors.lime, label: 'Burned in training'),
            ],
          ),
        ],
      ),
    );
  }

  static LineChartBarData _series(List<ChartPoint> points, Color color) => LineChartBarData(
    spots: [for (final p in points) FlSpot(p.x, p.y)],
    isCurved: true,
    curveSmoothness: 0.25,
    color: color,
    barWidth: 2.5,
    dotData: const FlDotData(show: false),
  );
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 3,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
        ),
        Gap.w8,
        Text(
          label,
          style: AppType.body(11.5, w: FontWeight.w600, c: AppColors.textMid),
        ),
      ],
    );
  }
}

class _SplitCard extends StatelessWidget {
  const _SplitCard({required this.split});

  final Map<MuscleGroup, int> split;

  @override
  Widget build(BuildContext context) {
    final entries = split.entries.where((e) => e.value > 0).toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    if (entries.isEmpty) {
      return GdCard(
        child: SizedBox(
          height: 100,
          child: Center(
            child: Text(
              'Train this week and the balance shows up here.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ),
      );
    }

    final max = entries.first.value;
    return GdCard(
      child: Column(
        children: [
          for (final e in entries)
            Padding(
              padding: const EdgeInsets.only(bottom: Gap.md),
              child: GdMacroBar(
                label: e.key.label,
                value: e.value.toDouble(),
                target: max.toDouble(),
                color: AppColors.pink,
                unit: 'sets',
              ),
            ),
        ],
      ),
    );
  }
}

// -------------------------------------------------------------- weigh-in

class _WeighInSheet extends StatefulWidget {
  const _WeighInSheet({required this.initial, required this.initialBodyFat, required this.onSave});

  final double initial;
  final double? initialBodyFat;
  final Future<void> Function(double kg, double? bodyFat, bool share) onSave;

  @override
  State<_WeighInSheet> createState() => _WeighInSheetState();
}

class _WeighInSheetState extends State<_WeighInSheet> {
  late double _kg = widget.initial;
  late double _bf = widget.initialBodyFat ?? 0;
  bool _share = false;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(Gap.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Weigh-in', style: Theme.of(context).textTheme.headlineMedium),
          Gap.h4,
          Text(
            'Same time of day, same conditions. That is what makes the trend real.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          Gap.h24,
          Center(
            child: Text(Fmt.weight(_kg), style: AppType.metric(42, c: AppColors.limeInk)),
          ),
          Slider(
            value: _kg.clamp(30, 200),
            min: 30,
            max: 200,
            onChanged: (v) => setState(() => _kg = v),
          ),
          Gap.h12,
          Row(
            children: [
              Text('Body fat', style: AppType.label()),
              const Spacer(),
              Text(
                _bf < 3 ? 'Skip' : '${_bf.round()}%',
                style: AppType.body(13, w: FontWeight.w800, c: AppColors.pinkInk),
              ),
            ],
          ),
          Slider(
            value: _bf.clamp(0, 55),
            min: 0,
            max: 55,
            onChanged: (v) => setState(() => _bf = v),
          ),
          Gap.h8,
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _share,
            onChanged: (v) => setState(() => _share = v),
            title: Text(
              'Share progress to your story',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ),
          Gap.h16,
          GdButton(
            label: 'Save weigh-in',
            icon: Icons.check_rounded,
            accent: AppColors.lime,
            expanded: true,
            onPressed: () => widget.onSave(_kg, _bf < 3 ? null : _bf, _share),
          ),
        ],
      ),
    );
  }
}
