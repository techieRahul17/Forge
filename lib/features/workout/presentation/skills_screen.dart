import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../core/widgets/gd_card.dart';
import '../../../data/models/exercise.dart';
import '../../../data/models/skill_ladder.dart';
import '../../../data/seed/exercise_seed.dart';
import '../../arena/presentation/game_widgets.dart';
import '../../profile/providers/profile_provider.dart';
import '../providers/skill_provider.dart';
import 'exercise_detail_screen.dart';
import 'start_workout.dart';

/// Bodyweight skill ladders: one move at a time, the next unlocked by hitting
/// the target in a logged session.
class SkillsScreen extends ConsumerWidget {
  const SkillsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ladders = ref.watch(skillProgressProvider);
    final cleared = ladders.fold(0, (n, p) => n + p.cleared);
    final total = ladders.fold(0, (n, p) => n + p.ladder.steps.length);

    return Scaffold(
      appBar: AppBar(title: const Text('Skill ladders')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.huge),
        children: [
          Text(
            'Each ladder goes from an easy version of a move to a hard one. Log three '
            'sets at the target in one session and the next step opens. Clear a hard '
            'step and the easier ones below it count as done.',
            style: AppType.body(14, h: 1.45, c: AppColors.textMid),
          ),
          Gap.h16,
          Row(
            children: [
              Text(
                '$cleared of $total steps cleared',
                style: AppType.body(13.5, w: FontWeight.w700),
              ),
              Gap.w12,
              Expanded(child: GameBar(total == 0 ? 0 : cleared / total, height: 6)),
            ],
          ),
          Gap.h24,
          ResponsiveGrid(
            minTileWidth: 340,
            maxColumns: 2,
            children: [for (final p in ladders) _LadderCard(progress: p)],
          ),
        ],
      ),
    );
  }
}

class _LadderCard extends ConsumerWidget {
  const _LadderCard({required this.progress});

  final LadderProgress progress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = progress;
    final ladder = p.ladder;
    final step = p.step;
    final move = ExerciseSeed.byId(step.exerciseId)!;
    final owned = ref.watch(gearProvider);
    bool missing(Exercise e) => !owned.hasGym && e.gear != null && !owned.contains(e.gear);

    return GdCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ExerciseThumb(exercise: move, size: 76),
              Gap.w16,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(ladder.name, style: AppType.display(24, w: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text(
                      p.finished
                          ? 'All ${ladder.steps.length} steps cleared'
                          : 'Step ${p.current + 1} of ${ladder.steps.length}: ${move.name}',
                      style: AppType.body(13.5, w: FontWeight.w600, c: AppColors.textMid),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Gap.h16,
          // One segment per step: done, the one you are on, still to come.
          Row(
            children: [
              for (var i = 0; i < ladder.steps.length; i++) ...[
                Expanded(
                  child: Container(
                    height: 6,
                    decoration: BoxDecoration(
                      color: p.isCleared(i) ? AppColors.lime : AppColors.surfaceHi,
                      borderRadius: BorderRadius.circular(99),
                      border: i == p.current && !p.finished
                          ? Border.all(color: AppColors.lime, width: 1.5)
                          : null,
                    ),
                  ),
                ),
                if (i < ladder.steps.length - 1) Gap.w4,
              ],
            ],
          ),
          if (!p.finished) ...[
            Gap.h12,
            Text(
              p.best[p.current] == 0
                  ? 'Target ${step.label}. Not logged yet.'
                  : 'Best so far ${p.best[p.current]}${step.hold ? ' s' : ''} in all '
                        '${step.sets} sets. Target ${step.target}${step.hold ? ' s' : ''}.',
              style: AppType.body(13, c: AppColors.textMid),
            ),
            Gap.h8,
            GameBar(p.toNext, height: 6),
          ],
          Gap.h16,
          for (final (i, s) in ladder.steps.indexed)
            _StepRow(
              index: i,
              step: s,
              progress: p,
              missing: missing(ExerciseSeed.byId(s.exerciseId)!),
            ),
          Gap.h12,
          GdButton(
            label: p.finished ? 'Keep it sharp' : 'Train this step',
            icon: Icons.play_arrow_rounded,
            expanded: true,
            style: p.finished ? GdButtonStyle.secondary : GdButtonStyle.primary,
            onPressed: () => startWorkout(context, ref, skillRoutine(p)),
          ),
        ],
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.index,
    required this.step,
    required this.progress,
    required this.missing,
  });

  final int index;
  final LadderStep step;
  final LadderProgress progress;

  /// The move needs gear the person has not said they own.
  final bool missing;

  @override
  Widget build(BuildContext context) {
    final move = ExerciseSeed.byId(step.exerciseId)!;
    final done = progress.isCleared(index);
    final now = index == progress.current && !progress.finished;
    final locked = progress.isLocked(index);

    return InkWell(
      borderRadius: Radii.rSm,
      onTap: () => context.push(Routes.exercise(move.id)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Gap.sm),
        child: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: done ? AppColors.lime : Colors.transparent,
                border: Border.all(
                  color: done || now ? AppColors.lime : AppColors.stroke,
                  width: now ? 2 : 1,
                ),
              ),
              child: done
                  ? const Icon(Icons.check_rounded, size: 16, color: AppColors.onAccent)
                  : Text(
                      '${index + 1}',
                      style: AppType.metric(13, c: now ? AppColors.limeInk : AppColors.textLow),
                    ),
            ),
            Gap.w12,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    move.name,
                    style: AppType.body(
                      14.5,
                      w: now ? FontWeight.w700 : FontWeight.w500,
                      c: locked ? AppColors.textLow : AppColors.textHi,
                    ),
                  ),
                  if (missing)
                    Text(
                      'Needs a ${move.gear!.label.toLowerCase()}',
                      style: AppType.body(12, c: AppColors.pinkInk),
                    ),
                ],
              ),
            ),
            Text(
              step.label,
              style: AppType.body(13, w: FontWeight.w600, c: AppColors.textMid),
            ),
            if (locked) ...[Gap.w8, Icon(Icons.lock_rounded, size: 15, color: AppColors.textLow)],
          ],
        ),
      ),
    );
  }
}
