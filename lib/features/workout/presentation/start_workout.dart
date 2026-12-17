import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../data/models/activity.dart';
import '../../../data/models/workout.dart';
import '../../activity/providers/activity_provider.dart';
import '../providers/workout_provider.dart';
import '../../../core/feedback/fx.dart';

/// Starts [routine] in the set logger, or in the follow-along player when
/// [follow] is set.
///
/// The same routine picks up where it was left. A different one asks first if
/// starting it would throw away logged sets.
Future<void> startWorkout(
  BuildContext context,
  WidgetRef ref,
  Routine routine, {
  bool follow = false,
  bool replace = false,
}) async {
  final outing = ref.read(activityTrackerProvider);
  if (outing != null && outing.started) {
    final router = GoRouter.of(context);
    Fx.error();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Your ${outing.type.noun} is still recording. Finish it first.'),
          action: SnackBarAction(label: 'Open', onPressed: () => router.push(Routes.liveActivity)),
        ),
      );
    return;
  }

  final active = ref.read(activeWorkoutProvider);
  final started = active != null && active.totalSets > 0;

  if (!started || active.routineId != routine.id) {
    if (started) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('${active.title} is still running'),
          content: Text(
            'Starting ${routine.name} deletes the '
            '${active.totalSets == 1 ? 'set' : '${active.totalSets} sets'} you logged in it.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text('Keep ${active.title}'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text('Start ${routine.name}'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    await ref.read(activeWorkoutProvider.notifier).start(routine);
  }

  if (!context.mounted) return;
  final route = follow ? Routes.followAlong : Routes.activeWorkout;
  replace ? context.pushReplacement(route) : context.push(route);
}
