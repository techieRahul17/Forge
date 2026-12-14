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
import '../../activity/presentation/activity_screen.dart';
import '../../activity/providers/activity_provider.dart';
import '../../../data/seed/exercise_seed.dart';
import '../../../data/seed/home_workout_seed.dart';
import '../../coach/providers/coach_provider.dart';
import '../providers/plan_provider.dart';
import '../providers/workout_provider.dart';
import 'gear_picker.dart';
import 'plan_card.dart';
import 'start_workout.dart';

/// Routines and history — the Hevy half of the app.
class WorkoutScreen extends ConsumerWidget {
  const WorkoutScreen({super.key});

  static const _accents = [AppColors.lime, AppColors.pink];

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
              backgroundColor: AppColors.void0,
              title: const Text('Train'),
              actions: [
                GdIconButton(
                  icon: Icons.menu_book_rounded,
                  tooltip: 'Exercise library',
                  onPressed: () => context.push(Routes.library),
                ),
                Gap.w8,
                GdIconButton(
                  icon: Icons.calendar_month_rounded,
                  tooltip: 'Plan my week',
                  accent: AppColors.lime,
                  filled: true,
                  onPressed: () => context.push(Routes.weekPlanner),
                ),
                Gap.w8,
                GdIconButton(
                  icon: Icons.auto_awesome_rounded,
                  tooltip: 'Review my split',
                  accent: AppColors.pink,
                  onPressed: () => _reviewSplit(context, ref),
                ),
                Gap.w16,
              ],
              bottom: TabBar(
                tabs: const [
                  Tab(text: 'Routines'),
                  Tab(text: 'History'),
                ],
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
          icon: const Icon(Icons.add_rounded),
          label: Text(
            'New routine',
            style: AppType.body(14, w: FontWeight.w800, c: AppColors.onAccent),
          ),
          onPressed: () async {
            final routine = await ref.read(routinesProvider.notifier).createBlank('New routine');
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
      return const Column(
        children: [
          Padding(padding: EdgeInsets.fromLTRB(Gap.lg, Gap.lg, Gap.lg, 0), child: _LibraryBanner()),
          Expanded(
            child: GdEmptyState(
              icon: Icons.list_alt_rounded,
              title: 'No routines yet',
              message: 'Create one and it will show up on the days you schedule it.',
            ),
          ),
        ],
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.lg, Gap.lg, 100),
      itemCount: routines.length + 1,
      separatorBuilder: (_, _) => Gap.h12,
      itemBuilder: (context, index) {
        if (index == 0) return const _LibraryBanner();
        final i = index - 1;
        final r = routines[i];
        return GdCard(
          onTap: () => context.push(Routes.routine(r.id)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(r.name, style: Theme.of(context).textTheme.headlineMedium),
              Gap.h4,
              Text(
                '${r.exercises.length} exercises, ${r.totalSets} sets, about ${r.estimatedMinutes} min',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              Gap.h12,
              GdWeekdays(days: r.weekdays, height: 30),
              GearNotice(
                routine: r,
                padding: const EdgeInsets.only(top: Gap.md),
              ),
              Gap.h16,
              Row(
                children: [
                  Expanded(
                    child: GdButton(
                      label: 'Start',
                      icon: Icons.play_arrow_rounded,
                      compact: true,
                      expanded: true,
                      onPressed: r.exercises.isEmpty ? null : () => startWorkout(context, ref, r),
                    ),
                  ),
                  Gap.w8,
                  Expanded(
                    child: GdButton(
                      label: 'Follow along',
                      icon: Icons.slideshow_rounded,
                      style: GdButtonStyle.secondary,
                      compact: true,
                      expanded: true,
                      onPressed: r.exercises.isEmpty
                          ? null
                          : () => startWorkout(context, ref, r, follow: true),
                    ),
                  ),
                  Gap.w8,
                  GdIconButton(
                    icon: Icons.tune_rounded,
                    tooltip: 'Edit routine',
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
        if (s.activity != null) return ActivityCard(session: s);
        return GdCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(s.title, style: Theme.of(context).textTheme.titleLarge)),
                  Text(Dates.relative(s.startedAt), style: AppType.label()),
                ],
              ),
              Gap.h12,
              Row(
                children: [
                  _HistoryStat(label: 'Volume', value: Fmt.kg(s.totalVolume, compactStyle: true)),
                  _HistoryStat(label: 'Sets', value: '${s.totalSets}'),
                  _HistoryStat(label: 'Time', value: '${s.duration.inMinutes}m'),
                  _HistoryStat(label: 'Burn', value: Fmt.int0(s.caloriesBurned)),
                ],
              ),
              if (s.heart case final h?) ...[
                Gap.h12,
                Row(
                  children: [
                    Icon(Icons.favorite_rounded, size: 15, color: AppColors.pinkInk),
                    Gap.w8,
                    Text(
                      '${h.avg} average, ${h.max} peak',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ],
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
          Text(label, style: AppType.label()),
          Gap.h4,
          Text(
            value,
            style: AppType.body(14, w: FontWeight.w800, c: AppColors.textHi),
          ),
        ],
      ),
    );
  }
}

/// Entry to the exercise library: demos, target muscles and how-tos.
class _LibraryBanner extends ConsumerWidget {
  const _LibraryBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(planStatusProvider);
    final tiles = IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _BannerTile(
              accent: AppColors.pinkInk,
              icon: Icons.play_lesson_rounded,
              title: 'Exercise library',
              subtitle: '${ExerciseSeed.all.length} moves, with demos',
              onTap: () => context.push(Routes.library),
            ),
          ),
          Gap.w12,
          Expanded(
            child: _BannerTile(
              accent: AppColors.limeInk,
              icon: Icons.home_rounded,
              title: 'Home workouts',
              subtitle:
                  '${HomeWorkoutSeed.all.length} sessions and ${HomeWorkoutSeed.plans.length} plans',
              onTap: () => context.push(Routes.homeWorkouts),
            ),
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (plan != null) ...[PlanCard(status: plan, lead: false), Gap.h12],
        tiles,
        Gap.h12,
        const _ActivityTile(),
      ],
    );
  }
}

/// Entry to GPS tracking.
class _ActivityTile extends ConsumerWidget {
  const _ActivityTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final week = ref.watch(activityWeekProvider);
    return GdCard(
      onTap: () => context.push(Routes.activity),
      padding: const EdgeInsets.all(Gap.md),
      child: Row(
        children: [
          Icon(Icons.directions_run_rounded, size: 28, color: AppColors.limeInk),
          Gap.w12,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Run, ride, walk', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(
                  week.count == 0
                      ? 'Live map, pace and every kilometre'
                      : '${Fmt.km(week.total)} km this week',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Icon(Icons.arrow_outward_rounded, size: 18, color: AppColors.textLow),
        ],
      ),
    );
  }
}

class _BannerTile extends StatelessWidget {
  const _BannerTile({
    required this.accent,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final Color accent;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GdCard(
      onTap: onTap,
      padding: const EdgeInsets.all(Gap.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 26, color: AppColors.ink(accent)),
              const Spacer(),
              Icon(Icons.arrow_outward_rounded, size: 18, color: AppColors.textLow),
            ],
          ),
          Gap.h12,
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(subtitle, style: Theme.of(context).textTheme.bodySmall, maxLines: 2),
        ],
      ),
    );
  }
}
