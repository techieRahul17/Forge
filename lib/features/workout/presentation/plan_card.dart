import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../core/widgets/gd_card.dart';
import '../providers/plan_provider.dart';
import 'start_workout.dart';

/// The plan being followed, with its next session one tap away.
class PlanCard extends ConsumerWidget {
  const PlanCard({super.key, required this.status, this.lead = true});

  final PlanStatus status;

  /// Filled with lime. Off when something else on the screen already is.
  final bool lead;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = status.plan;
    final hi = lead ? AppColors.onAccent : AppColors.textHi;
    final mid = lead ? AppColors.onAccent : AppColors.textMid;
    final fill = lead ? AppColors.lime : null;

    if (status.finished) {
      return GdCard(
        fill: fill,
        onTap: () => context.push(Routes.plan(plan.id)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${plan.name}, done', style: AppType.display(26, c: hi, h: 1)),
            Gap.h8,
            Text(
              'All ${plan.total} sessions finished. Run it again or pick a harder one.',
              style: AppType.body(14.5, c: mid, h: 1.4),
            ),
            Gap.h16,
            GdButton(
              label: 'Pick the next plan',
              style: lead ? GdButtonStyle.onAccent : GdButtonStyle.primary,
              onPressed: () {
                ref.read(activePlanProvider.notifier).stop();
                context.push(Routes.homeWorkouts);
              },
            ),
          ],
        ),
      );
    }

    final next = status.next;
    final routine = plan.session(next);
    return GdCard(
      fill: fill,
      onTap: () => context.push(Routes.plan(plan.id)),
      padding: const EdgeInsets.all(Gap.xl - 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${plan.name}, week ${plan.weekOf(next) + 1} of ${plan.weeks}',
            style: AppType.body(13.5, w: FontWeight.w600, c: mid),
          ),
          Gap.h8,
          Text(
            routine.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppType.display(lead ? 34 : 24, c: hi, h: 0.98),
          ),
          Gap.h8,
          Text(
            '${routine.exercises.length} ${routine.exercises.length == 1 ? 'move' : 'moves'}, '
            '${routine.totalSets} sets, about ${routine.estimatedMinutes} min',
            style: AppType.body(14.5, c: mid),
          ),
          Gap.h16,
          PlanDots(status: status, color: hi),
          const SizedBox(height: 20),
          Wrap(
            spacing: Gap.sm,
            runSpacing: Gap.sm,
            children: [
              GdButton(
                label: 'Follow along',
                icon: Icons.play_arrow_rounded,
                style: lead ? GdButtonStyle.onAccent : GdButtonStyle.primary,
                onPressed: () => startWorkout(context, ref, routine, follow: true),
              ),
              GdButton(
                label: 'Set list',
                icon: Icons.checklist_rounded,
                style: lead ? GdButtonStyle.onAccent : GdButtonStyle.secondary,
                onPressed: () => startWorkout(context, ref, routine),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// This week's sessions: filled when done.
class PlanDots extends StatelessWidget {
  const PlanDots({super.key, required this.status, required this.color});

  final PlanStatus status;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final plan = status.plan;
    final first = plan.weekOf(status.next) * plan.perWeek;
    final done = [
      for (var i = first; i < first + plan.perWeek; i++)
        if (status.done.contains(i)) i,
    ].length;
    return Semantics(
      label: '$done of ${plan.perWeek} sessions done this week',
      child: Row(
        children: [
          for (var i = first; i < first + plan.perWeek; i++)
            Expanded(
              child: Container(
                height: 6,
                margin: EdgeInsets.only(right: i == first + plan.perWeek - 1 ? 0 : 5),
                decoration: BoxDecoration(
                  color: status.done.contains(i) ? color : color.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
