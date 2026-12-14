import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../data/models/nutrition.dart';
import '../../../data/seed/exercise_seed.dart';
import '../../../data/seed/home_workout_seed.dart';
import '../../../services/ai/coach_markup.dart';
import '../../workout/presentation/start_workout.dart';
import '../../workout/providers/workout_provider.dart';

/// A reply from the coach: formatted text, then buttons that act on it.
class CoachReply extends ConsumerWidget {
  const CoachReply({super.key, required this.text, this.finished = true, this.onLeave});

  /// The raw reply, markup included. It may still be arriving.
  final String text;

  /// Buttons wait for the end, so nothing moves under a finger.
  final bool finished;

  /// Runs before a button navigates, to close the sheet this sits in.
  final VoidCallback? onLeave;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final parsed = CoachText.parse(text);
    final buttons = [
      if (finished)
        for (final a in parsed.actions) ?_resolve(context, ref, a),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, b) in CoachBlock.parse(parsed.body).indexed) _Block(block: b, first: i == 0),
        if (buttons.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: Gap.lg),
            child: Wrap(
              spacing: Gap.sm,
              runSpacing: Gap.sm,
              children: [
                for (final (i, b) in buttons.indexed)
                  GdButton(
                    label: b.label,
                    icon: b.icon,
                    compact: true,
                    style: i == 0 ? GdButtonStyle.primary : GdButtonStyle.secondary,
                    onPressed: () {
                      onLeave?.call();
                      b.run();
                    },
                  ),
              ],
            ),
          ),
      ],
    );
  }

  /// Null when the coach named something that does not exist, so a made-up id
  /// can never become a button.
  ({String label, IconData icon, VoidCallback run})? _resolve(
    BuildContext context,
    WidgetRef ref,
    CoachAction a,
  ) {
    final router = GoRouter.of(context);
    switch (a.kind) {
      case CoachActionKind.start:
        final r = ref.read(routinesProvider).where((r) => r.id == a.value).firstOrNull;
        // A sheet is gone by the time a workout would start from it.
        if (r == null || r.exercises.isEmpty || onLeave != null) return null;
        return (
          label: 'Start ${r.name}',
          icon: Icons.play_arrow_rounded,
          run: () => startWorkout(context, ref, r),
        );
      case CoachActionKind.workout:
        final w = HomeWorkoutSeed.byId(a.value);
        if (w == null) return null;
        return (
          label: w.name,
          icon: Icons.home_rounded,
          run: () => router.push(Routes.homeWorkout(w.id)),
        );
      case CoachActionKind.plan:
        final p = HomeWorkoutSeed.planById(a.value);
        if (p == null) return null;
        return (
          label: p.name,
          icon: Icons.calendar_month_rounded,
          run: () => router.push(Routes.plan(p.id)),
        );
      case CoachActionKind.exercise:
        final e = ExerciseSeed.byId(a.value);
        if (e == null) return null;
        return (
          label: 'Watch ${e.name}',
          icon: Icons.play_lesson_rounded,
          run: () => router.push(Routes.exercise(e.id)),
        );
      case CoachActionKind.open:
        return switch (a.value) {
          'food' => (
            label: 'Log a meal',
            icon: Icons.restaurant_rounded,
            run: () => router.push(Routes.foodSearch, extra: MealSlotX.at(DateTime.now())),
          ),
          'progress' => (
            label: 'See my progress',
            icon: Icons.show_chart_rounded,
            run: () => router.go(Routes.progress),
          ),
          'weigh-in' => (
            label: 'Log a weigh-in',
            icon: Icons.monitor_weight_rounded,
            run: () => router.go(Routes.progress),
          ),
          'week' => (
            label: 'Plan my week',
            icon: Icons.calendar_month_rounded,
            run: () => router.push(Routes.weekPlanner),
          ),
          'workouts' => (
            label: 'Home workouts',
            icon: Icons.home_rounded,
            run: () => router.push(Routes.homeWorkouts),
          ),
          'run' => (
            label: 'Track a run, ride or walk',
            icon: Icons.directions_run_rounded,
            run: () => router.push(Routes.activity),
          ),
          'build' => (
            label: 'Build a session',
            icon: Icons.tune_rounded,
            run: () => router.push(Routes.builder),
          ),
          'devices' => (
            label: 'Connect a device',
            icon: Icons.watch_rounded,
            run: () => router.push(Routes.devices),
          ),
          _ => null,
        };
      case CoachActionKind.ask:
        return null; // Follow-ups are shown by the chat, under the last reply.
    }
  }
}

class _Block extends StatelessWidget {
  const _Block({required this.block, required this.first});

  final CoachBlock block;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final heading = block.kind == CoachBlockKind.heading;
    final listed = block.kind == CoachBlockKind.bullet || block.kind == CoachBlockKind.numbered;
    final base = heading
        ? AppType.display(16, w: FontWeight.w700)
        : AppType.body(15, h: 1.5, c: AppColors.textHi);
    final words = Text.rich(
      TextSpan(
        children: [
          for (final s in block.spans)
            TextSpan(
              text: s.text,
              style: s.bold ? const TextStyle(fontWeight: FontWeight.w800) : null,
            ),
        ],
      ),
      style: base,
    );
    return Padding(
      padding: EdgeInsets.only(top: first ? 0 : (listed ? 6 : Gap.md)),
      child: !listed
          ? words
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 22,
                  child: block.kind == CoachBlockKind.numbered
                      ? Text(
                          block.marker,
                          style: base.copyWith(
                            fontWeight: FontWeight.w800,
                            color: AppColors.pinkInk,
                          ),
                        )
                      : Padding(
                          padding: const EdgeInsets.only(top: 9, left: 2),
                          child: Align(
                            alignment: Alignment.topLeft,
                            child: Container(
                              width: 5,
                              height: 5,
                              decoration: BoxDecoration(
                                color: AppColors.pinkInk,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                        ),
                ),
                Expanded(child: words),
              ],
            ),
    );
  }
}
