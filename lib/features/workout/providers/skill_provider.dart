import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/skill_ladder.dart';
import '../../../data/models/workout.dart';
import '../../../data/seed/ladder_seed.dart';
import 'workout_provider.dart';

/// Every ladder, read from the log. Changes the moment a session is saved.
final skillProgressProvider = Provider<List<LadderProgress>>((ref) {
  final sessions = ref.watch(sessionsProvider);
  return [for (final l in LadderSeed.all) LadderProgress.of(l, sessions)];
});

/// A step one session cleared, and what it opened up.
typedef SkillUnlock = ({SkillLadder ladder, LadderStep cleared, LadderStep? next});

/// What [sessionId] cleared, comparing the log with and without it.
final skillUnlocksProvider = Provider.family<List<SkillUnlock>, String>((ref, sessionId) {
  final sessions = ref.watch(sessionsProvider);
  final before = sessions.where((s) => s.id != sessionId).toList();
  return [
    for (final l in LadderSeed.all)
      if (LadderProgress.of(l, sessions) case final after
          when after.cleared > LadderProgress.of(l, before).cleared)
        (ladder: l, cleared: l.steps[after.cleared - 1], next: after.finished ? null : after.step),
  ];
});

/// A short session for the step someone is on: the step itself, then two sets
/// of the one below it to finish, which builds the volume the step needs.
Routine skillRoutine(LadderProgress p) {
  final step = p.step;
  final below = p.current > 0 ? p.ladder.steps[p.current - 1] : null;
  return Routine(
    id: 'skill:${p.ladder.id}',
    name: '${p.ladder.name} ladder',
    note: 'Clear it with ${step.label} in one session.',
    exercises: [
      RoutineExercise(
        exerciseId: step.exerciseId,
        sets: step.sets,
        reps: step.target,
        restSec: 120,
      ),
      if (below != null)
        RoutineExercise(exerciseId: below.exerciseId, sets: 2, reps: below.target, restSec: 75),
    ],
  );
}
