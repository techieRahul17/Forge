import 'dart:math' as math;

import 'exercise.dart';
import 'workout.dart';

/// One rung: a move and the target that clears it.
class LadderStep {
  const LadderStep(this.exerciseId, this.target, {this.sets = 3, this.hold = false});

  final String exerciseId;

  /// Reps per set, or seconds per set when [hold] is true.
  final int target;
  final int sets;
  final bool hold;

  /// "3 × 12" or "3 × 45 s".
  String get label => '$sets × $target${hold ? ' s' : ''}';
}

/// A bodyweight skill, from the easiest version to the hardest.
class SkillLadder {
  const SkillLadder({
    required this.id,
    required this.name,
    required this.blurb,
    required this.steps,
    this.needs,
  });

  final String id;
  final String name;
  final String blurb;
  final List<LadderStep> steps;

  /// Something the later steps need, such as a pull-up bar.
  final Gear? needs;
}

/// Where someone stands on a [SkillLadder], worked out from their log.
class LadderProgress {
  const LadderProgress({required this.ladder, required this.cleared, required this.best});

  final SkillLadder ladder;

  /// Steps behind them: one past the highest step they have cleared. Clearing
  /// a hard step clears the easier ones too, so nobody who can already do
  /// push-ups has to log knee push-ups first.
  final int cleared;

  /// Per step, the best "worst set" of a session: what they managed in every
  /// one of the target number of sets.
  final List<int> best;

  bool get finished => cleared >= ladder.steps.length;

  /// The step to train now. The last step once the ladder is finished.
  int get current => math.min(cleared, ladder.steps.length - 1);

  LadderStep get step => ladder.steps[current];

  bool isCleared(int i) => i < cleared;
  bool isLocked(int i) => i > cleared;

  /// 0..1 toward clearing the current step.
  double get toNext => finished ? 1 : (best[current] / step.target).clamp(0.0, 1.0);

  /// Reads the log. A step is cleared by one session with [LadderStep.sets]
  /// finished sets of the move, each at or over the target.
  static LadderProgress of(SkillLadder ladder, Iterable<WorkoutSession> sessions) {
    final best = List.filled(ladder.steps.length, 0);
    for (final s in sessions) {
      if (!s.isFinished) continue;
      for (final log in s.logs) {
        for (final (i, step) in ladder.steps.indexed) {
          if (log.exerciseId != step.exerciseId) continue;
          final reps = [
            for (final set in log.sets)
              if (set.done) set.reps,
          ]..sort((a, b) => b.compareTo(a));
          // The weakest of the best N sets is what they can do N times.
          final worst = reps.length >= step.sets ? reps[step.sets - 1] : 0;
          best[i] = math.max(best[i], worst);
        }
      }
    }
    var cleared = 0;
    for (final (i, step) in ladder.steps.indexed) {
      if (best[i] >= step.target) cleared = i + 1;
    }
    return LadderProgress(ladder: ladder, cleared: cleared, best: best);
  }
}
