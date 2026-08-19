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
import '../../../data/models/workout.dart';
import '../../coach/providers/coach_provider.dart';
import '../providers/workout_provider.dart';

/// Routines and history — the Hevy half of the app.
class WorkoutScreen extends ConsumerWidget {
  const WorkoutScreen({super.key});

  static const _accents = [
    AppColors.volt,
    AppColors.plasma,
    AppColors.ember,
    AppColors.aqua,
    AppColors.rose,
  ];

  static Color accentFor(int index) => _accents[index % _accents.length];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routines = ref.watch(routinesProvider);
    final sessions = ref.watch(sessionsProvider).where((s) => s.isFinished).toList();

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        body: NestedScrollView(
          headerSliverBuilder: (context, _) => [
            SliverAppBar(
              pinned: true,
              backgroundColor: AppColors.void0.withValues(alpha: 0.9),
              title: const Text('Train'),
              actions: [
                GdIconButton(
                  icon: Icons.calendar_month_rounded,
                  tooltip: 'Plan my week',
                  accent: AppColors.volt,
                  filled: true,
                  onPressed: () => context.push(Routes.weekPlanner),
                ),
                Gap.w8,
                GdIconButton(
                  icon: Icons.auto_awesome_rounded,
                  tooltip: 'Review my split',
                  accent: AppColors.plasma,
                  onPressed: () => _reviewSplit(context, ref),
                ),
                Gap.w16,
              ],
              bottom: TabBar(
                indicatorColor: AppColors.voltInk,
                indicatorSize: TabBarIndicatorSize.label,
                labelColor: AppColors.voltInk,
                unselectedLabelColor: AppColors.textLow,
                tabs: const [Tab(text: 'Routines'), Tab(text: 'History')],
              ),
            ),
          ],
          body: TabBarView(
            children: [
              _RoutinesTab(routines: routines),
              _HistoryTab(sessions: sessions),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: AppColors.volt,
          foregroundColor: const Color(0xFF0A1400),
          icon: const Icon(Icons.add_rounded),
          label: Text('New routine',
              style: AppType.body(14, w: FontWeight.w800, c: const Color(0xFF0A1400))),
          onPressed: () async {
            final routine =
                await ref.read(routinesProvider.notifier).createBlank('New routine');
            if (context.mounted) context.push(Routes.routine(routine.id));
          },
        ),
      ),
    );
  }

  /// Streams the coach's critique of the whole split into a sheet.
  void _reviewSplit(BuildContext context, WidgetRef ref) {
    AiStreamSheet.show(
      context,
      title: 'Split review',
      stream: ref.read(coachOneShotProvider).reviewRoutines(),
    );
  }
}

class _RoutinesTab extends ConsumerWidget {
  const _RoutinesTab({required this.routines});

  final List<Routine> routines;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (routines.isEmpty) {
      return const GdEmptyState(
        icon: Icons.list_alt_rounded,
        title: 'No routines yet',
        message: 'Create one and it will show up on the days you schedule it.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.lg, Gap.lg, 100),
      itemCount: routines.length,
      separatorBuilder: (_, _) => Gap.h12,
      itemBuilder: (context, i) {
        final r = routines[i];
        final accent = WorkoutScreen.accentFor(r.accentIndex);
        return GdCard(
          accent: accent,
          onTap: () => context.push(Routes.routine(r.id)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(r.name, style: Theme.of(context).textTheme.headlineSmall),
                  ),
                  Text('~${r.estimatedMinutes} min', style: AppType.overline()),
                ],
              ),
              Gap.h8,
              Text(
                '${r.exercises.length} exercises · ${r.totalSets} sets',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              Gap.h12,
              _WeekdayStrip(days: r.weekdays, accent: accent),
              Gap.h16,
              Row(
                children: [
                  Expanded(
                    child: GdButton(
                      label: 'Start',
                      icon: Icons.play_arrow_rounded,
                      accent: accent,
                      compact: true,
                      expanded: true,
                      onPressed: r.exercises.isEmpty
                          ? null
                          : () async {
                              await ref.read(activeWorkoutProvider.notifier).start(r);
                              if (context.mounted) context.push(Routes.activeWorkout);
                            },
                    ),
                  ),
                  Gap.w8,
                  GdButton(
                    label: 'Edit',
                    icon: Icons.tune_rounded,
                    style: GdButtonStyle.secondary,
                    compact: true,
                    onPressed: () => context.push(Routes.routine(r.id)),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _HistoryTab extends StatelessWidget {
  const _HistoryTab({required this.sessions});

  final List<WorkoutSession> sessions;

  @override
  Widget build(BuildContext context) {
    if (sessions.isEmpty) {
      return const GdEmptyState(
        icon: Icons.history_rounded,
        title: 'No sessions yet',
        message: 'Finish a workout and it lands here with every set you logged.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.lg, Gap.lg, 100),
      itemCount: sessions.length,
      separatorBuilder: (_, _) => Gap.h12,
      itemBuilder: (context, i) {
        final s = sessions[i];
        return GdCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(s.title, style: Theme.of(context).textTheme.titleLarge),
                  ),
                  Text(Dates.relative(s.startedAt), style: AppType.overline()),
                ],
              ),
              Gap.h12,
              Row(
                children: [
                  _HistoryStat(
                      label: 'Volume', value: Fmt.kg(s.totalVolume, compactStyle: true)),
                  _HistoryStat(label: 'Sets', value: '${s.totalSets}'),
                  _HistoryStat(label: 'Time', value: '${s.duration.inMinutes}m'),
                  _HistoryStat(label: 'Burn', value: Fmt.int0(s.caloriesBurned)),
                ],
              ),
              if (s.note.isNotEmpty) ...[
                Gap.h12,
                Text(s.note, style: Theme.of(context).textTheme.bodySmall),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _HistoryStat extends StatelessWidget {
  const _HistoryStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(), style: AppType.overline()),
          Gap.h4,
          Text(value, style: AppType.body(14, w: FontWeight.w800, c: AppColors.textHi)),
        ],
      ),
    );
  }
}

class _WeekdayStrip extends StatelessWidget {
  const _WeekdayStrip({required this.days, required this.accent});

  final List<int> days;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var d = DateTime.monday; d <= DateTime.sunday; d++) ...[
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: days.contains(d) ? accent.withValues(alpha: 0.18) : Colors.transparent,
              border: Border.all(
                color: days.contains(d) ? accent : AppColors.stroke,
              ),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              Dates.weekdayShort(d),
              style: AppType.body(11,
                  w: FontWeight.w700, c: days.contains(d) ? accent : AppColors.textLow),
            ),
          ),
          if (d != DateTime.sunday) Gap.w4,
        ],
      ],
    );
  }
}
