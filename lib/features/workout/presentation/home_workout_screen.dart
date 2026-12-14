import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/calorie_math.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../core/widgets/gd_stats.dart';
import '../../../data/models/exercise.dart';
import '../../../data/models/exercise_guide.dart';
import '../../../data/models/home_workout.dart';
import '../../../data/models/workout.dart';
import '../../../data/seed/exercise_seed.dart';
import '../../../data/seed/home_workout_seed.dart';
import '../../profile/providers/profile_provider.dart';
import '../providers/plan_provider.dart';
import '../providers/workout_provider.dart';
import 'exercise_detail_screen.dart';
import 'gear_picker.dart';
import 'plan_card.dart';
import 'start_workout.dart';

/// One ready-made workout: what is in it, and two ways to start it.
class HomeWorkoutScreen extends ConsumerWidget {
  const HomeWorkoutScreen({super.key, required this.workoutId});

  final String workoutId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = HomeWorkoutSeed.byId(workoutId);
    if (w == null) return const _Missing(what: 'workout');

    final routine = w.toRoutine();
    final kcal = CalorieMath.forRoutinePreview(
      routine,
      ref.watch(profileProvider.select((p) => p?.weightKg)) ?? 75,
    );
    final rounds = w.rounds == 1 ? '1 round' : '${w.rounds} rounds';

    return Scaffold(
      appBar: AppBar(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.xl),
        children: [
          Text(w.name, style: AppType.display(40, w: FontWeight.w800, h: 0.95)),
          Gap.h12,
          Text(w.blurb, style: AppType.body(15.5, h: 1.5, c: AppColors.textMid)),
          Gap.h16,
          Wrap(
            spacing: Gap.sm,
            runSpacing: Gap.sm,
            children: [
              GdBadge(w.level.label, color: AppColors.pink),
              GdBadge(w.gear.isEmpty ? 'No equipment' : w.gear.summary),
              if (w.quiet) const GdBadge('No jumping', icon: Icons.volume_off_rounded),
            ],
          ),
          Gap.h24,
          Row(
            children: [
              _Number(value: '${w.minutes}', label: 'minutes'),
              _Number(value: '${kcal.round()}', label: 'kcal, about'),
              _Number(value: '${routine.totalSets}', label: 'sets'),
            ],
          ),
          GearNotice(
            routine: routine,
            padding: const EdgeInsets.only(top: Gap.lg),
          ),
          Gap.h32,
          GdSectionHeader(
            title: w.circuit ? '$rounds of' : 'In this order',
            subtitle: w.circuit
                ? 'Rest ${w.restSec} seconds between moves'
                : 'Finish every set of a move before the next. Rest ${w.restSec} seconds',
          ),
          for (final m in w.moves) MoveRow(move: m, sets: w.circuit ? null : w.rounds),
          Gap.h16,
          GdButton(
            label: 'Save to my routines',
            icon: Icons.add_rounded,
            style: GdButtonStyle.secondary,
            expanded: true,
            onPressed: () => saveHomeWorkout(context, ref, w),
          ),
        ],
      ),
      bottomNavigationBar: WorkoutStartBar(
        onFollow: () => startWorkout(context, ref, routine, follow: true),
        onList: () => startWorkout(context, ref, routine),
      ),
    );
  }
}

/// A copy of their own, so it can be edited and put on a day of the week.
Future<void> saveHomeWorkout(BuildContext context, WidgetRef ref, HomeWorkout w) async {
  final routine = w.toRoutine(id: const Uuid().v4());
  final router = GoRouter.of(context);
  final messenger = ScaffoldMessenger.of(context);
  await ref.read(routinesProvider.notifier).add(routine);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text('${w.name} is in your routines'),
        action: SnackBarAction(
          label: 'Pick days',
          onPressed: () => router.push(Routes.routine(routine.id)),
        ),
      ),
    );
}

class _Number extends StatelessWidget {
  const _Number({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: AppType.metric(30)),
        Text(label, style: AppType.body(13, c: AppColors.textMid)),
      ],
    ),
  );
}

/// One move of a session. Tapping it opens the demo.
class MoveRow extends StatelessWidget {
  const MoveRow({super.key, required this.move, required this.sets, this.trailing});

  final Move move;

  /// Null in a circuit, where the heading already says how many rounds.
  final int? sets;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final e = ExerciseSeed.byId(move.id)!;
    final amount = move.workSec > 0 ? '${move.workSec} s' : '${move.reps}';
    return InkWell(
      borderRadius: Radii.rMd,
      onTap: () => openExerciseGuide(context, e.id),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Gap.sm),
        child: Row(
          children: [
            ExerciseThumb(exercise: e, size: 64),
            Gap.w16,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e.name, style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 2),
                  Text(targetSummary(e, max: 2), style: AppType.body(13, c: AppColors.textMid)),
                ],
              ),
            ),
            Gap.w12,
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  sets == null ? amount : '$sets x $amount',
                  style: AppType.metric(18, c: AppColors.limeInk),
                ),
                if (move.weightKg > 0)
                  Text(
                    '${move.weightKg.round()} kg',
                    style: AppType.body(12.5, c: AppColors.textMid),
                  ),
              ],
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

/// The two ways to start a ready-made session.
class WorkoutStartBar extends StatelessWidget {
  const WorkoutStartBar({super.key, required this.onFollow, required this.onList});

  final VoidCallback onFollow;
  final VoidCallback onList;

  @override
  Widget build(BuildContext context) => SafeArea(
    minimum: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.lg),
    child: Row(
      children: [
        Expanded(
          flex: 3,
          child: GdButton(
            label: 'Follow along',
            icon: Icons.play_arrow_rounded,
            expanded: true,
            onPressed: onFollow,
          ),
        ),
        Gap.w8,
        Expanded(
          flex: 2,
          child: GdButton(
            label: 'Set list',
            style: GdButtonStyle.secondary,
            expanded: true,
            onPressed: onList,
          ),
        ),
      ],
    ),
  );
}

class _Missing extends StatelessWidget {
  const _Missing({required this.what});

  final String what;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    body: GdEmptyState(
      icon: Icons.search_off_rounded,
      title: 'That $what is gone',
      message: 'It may have been renamed. The full list is one tap away.',
      action: GdButton(
        label: 'See home workouts',
        onPressed: () => context.pushReplacement(Routes.homeWorkouts),
      ),
    ),
  );
}

/// A plan from first day to last.
class HomePlanScreen extends ConsumerWidget {
  const HomePlanScreen({super.key, required this.planId});

  final String planId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = HomeWorkoutSeed.planById(planId);
    if (plan == null) return const _Missing(what: 'plan');

    final active = ref.watch(planStatusProvider);
    final status = active?.plan.id == plan.id ? active : null;
    final gear = ref.watch(gearProvider);

    return Scaffold(
      appBar: AppBar(
        actions: [
          if (status != null)
            TextButton(
              onPressed: () => _stop(context, ref, plan),
              child: Text(
                'Stop plan',
                style: AppType.body(14, w: FontWeight.w700, c: AppColors.pinkInk),
              ),
            ),
          Gap.w8,
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.xl),
        children: [
          Text(plan.name, style: AppType.display(40, w: FontWeight.w800, h: 0.95)),
          Gap.h12,
          Text(plan.blurb, style: AppType.body(15.5, h: 1.5, c: AppColors.textMid)),
          Gap.h16,
          Wrap(
            spacing: Gap.sm,
            runSpacing: Gap.sm,
            children: [
              GdBadge(plan.level.label, color: AppColors.pink),
              GdBadge('${plan.weeks} weeks'),
              GdBadge('${plan.perWeek} a week'),
              GdBadge(plan.gear.isEmpty ? 'No equipment' : plan.gear.summary),
              if (plan.quiet) const GdBadge('No jumping', icon: Icons.volume_off_rounded),
            ],
          ),
          if (!plan.canDoWith(gear)) ...[
            Gap.h16,
            Text(
              'You will need: ${plan.gear.difference(gear).summary.toLowerCase()}.',
              style: AppType.body(14, w: FontWeight.w600, c: AppColors.pinkInk),
            ),
          ],
          if (status != null) ...[Gap.h24, PlanCard(status: status)],
          Gap.h24,
          for (var week = 0; week < plan.weeks; week++)
            _Week(plan: plan, week: week, status: status),
        ],
      ),
      bottomNavigationBar: status != null
          ? null
          : SafeArea(
              minimum: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.lg),
              child: GdButton(
                label: 'Start this plan',
                icon: Icons.flag_rounded,
                expanded: true,
                onPressed: () => _start(context, ref, plan, active),
              ),
            ),
    );
  }

  Future<void> _start(
    BuildContext context,
    WidgetRef ref,
    HomePlan plan,
    PlanStatus? current,
  ) async {
    if (current != null && !current.finished) {
      final ok = await _confirm(
        context,
        title: 'Switch plans?',
        body:
            'You are ${current.done.length} of ${current.plan.total} sessions into '
            '${current.plan.name}. Your workouts stay in history, but the plan starts over if you '
            'come back to it.',
        yes: 'Switch',
      );
      if (!ok) return;
    }
    await ref.read(activePlanProvider.notifier).start(plan);
  }

  Future<void> _stop(BuildContext context, WidgetRef ref, HomePlan plan) async {
    final ok = await _confirm(
      context,
      title: 'Stop ${plan.name}?',
      body: 'Your finished workouts stay in history. Starting it again begins at week 1.',
      yes: 'Stop plan',
    );
    if (ok) await ref.read(activePlanProvider.notifier).stop();
  }

  static Future<bool> _confirm(
    BuildContext context, {
    required String title,
    required String body,
    required String yes,
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep going'),
            ),
            TextButton(onPressed: () => Navigator.pop(context, true), child: Text(yes)),
          ],
        ),
      ) ??
      false;
}

class _Week extends ConsumerWidget {
  const _Week({required this.plan, required this.week, required this.status});

  final HomePlan plan;
  final int week;
  final PlanStatus? status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final first = week * plan.perWeek;
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Week ${week + 1}', style: Theme.of(context).textTheme.titleLarge),
              if (plan.isDeload(week)) ...[
                Gap.w8,
                const GdBadge('Easier, to finish fresh', color: AppColors.pink),
              ],
            ],
          ),
          Gap.h8,
          for (var i = first; i < first + plan.perWeek; i++)
            _SessionRow(
              routine: plan.session(i),
              done: status?.done.contains(i) ?? false,
              next: status?.next == i,
              onTap: () => context.push(Routes.homeWorkout(plan.workoutAt(i).id)),
            ),
        ],
      ),
    );
  }
}

class _SessionRow extends StatelessWidget {
  const _SessionRow({
    required this.routine,
    required this.done,
    required this.next,
    required this.onTap,
  });

  final Routine routine;
  final bool done;
  final bool next;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: Radii.rMd,
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: Gap.sm + 2),
      child: Row(
        children: [
          Icon(
            done
                ? Icons.check_circle_rounded
                : next
                ? Icons.play_circle_fill_rounded
                : Icons.circle_outlined,
            size: 22,
            color: done || next ? AppColors.limeInk : AppColors.textLow,
            semanticLabel: done
                ? 'Done'
                : next
                ? 'Next'
                : null,
          ),
          Gap.w12,
          Expanded(
            child: Text(
              routine.name,
              style: AppType.body(
                15,
                w: next ? FontWeight.w800 : FontWeight.w600,
                c: done ? AppColors.textMid : AppColors.textHi,
              ),
            ),
          ),
          Text('${routine.estimatedMinutes} min', style: AppType.body(13.5, c: AppColors.textMid)),
        ],
      ),
    ),
  );
}
