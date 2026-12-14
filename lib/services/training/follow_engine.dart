import 'package:flutter/foundation.dart';

import '../../data/models/exercise.dart';
import '../../data/models/exercise_guide.dart';
import '../../data/models/workout.dart';
import '../../data/seed/exercise_guide_seed.dart';
import '../demo/exercise_demo.dart';

enum FollowPhase { ready, work, rest, done }

/// One thing the player asks of you: get ready, do a set, or rest.
class FollowStep {
  const FollowStep({
    required this.phase,
    required this.exercise,
    required this.exerciseIndex,
    required this.setIndex,
    required this.setCount,
    required this.duration,
    this.reps = 0,
    this.holdSec = 0,
    this.weightKg = 0,
    this.minutes = false,
  });

  final FollowPhase phase;

  /// The move being done or, for ready and rest steps, the one coming up.
  final Exercise exercise;

  /// Position of [exercise] in the session's logs.
  final int exerciseIndex;
  final int setIndex;
  final int setCount;
  final Duration duration;

  /// Zero for holds and timed moves, which count seconds instead.
  final int reps;
  final int holdSec;
  final double weightKg;

  /// One long stretch logged in minutes, with no sets.
  final bool minutes;

  bool get counted => reps > 0;

  /// One loop of the demo, which is one rep.
  Duration get loop => FollowPlan.repPeriod(exercise);

  ExerciseGuide? get guide => ExerciseGuideSeed.byId(exercise.id);

  /// This set's lead-in: what you see while you rest before it.
  FollowStep leadIn(FollowPhase phase, Duration duration) => FollowStep(
    phase: phase,
    exercise: exercise,
    exerciseIndex: exerciseIndex,
    setIndex: setIndex,
    setCount: setCount,
    reps: reps,
    holdSec: holdSec,
    weightKg: weightKg,
    minutes: minutes,
    duration: duration,
  );
}

/// Turns a session into a flat list of steps.
abstract final class FollowPlan {
  static const ready = Duration(seconds: 10);
  static const _defaultHold = 30;
  static const _defaultRest = 60;

  /// Unfinished sets only, so leaving halfway and coming back carries on from
  /// the next set. [rests] is seconds of rest by exercise id.
  static List<FollowStep> build(
    WorkoutSession session, {
    required Exercise? Function(String id) lookup,
    Map<String, int> rests = const {},
  }) {
    final work = <FollowStep>[];
    for (final (i, log) in session.logs.indexed) {
      final e = lookup(log.exerciseId);
      if (e == null) continue;
      if (e.isCardio && log.workSec == 0) {
        if (log.durationMin <= 0) continue;
        work.add(
          FollowStep(
            phase: FollowPhase.work,
            exercise: e,
            exerciseIndex: i,
            minutes: true,
            setIndex: 0,
            setCount: 1,
            holdSec: log.durationMin * 60,
            duration: Duration(minutes: log.durationMin),
          ),
        );
        continue;
      }
      for (final (s, set) in log.sets.indexed) {
        if (set.done) continue;
        final hold = log.workSec > 0 ? log.workSec : holdSeconds(e, set.reps);
        final reps = set.reps.clamp(1, 999);
        work.add(
          FollowStep(
            phase: FollowPhase.work,
            exercise: e,
            exerciseIndex: i,
            setIndex: s,
            setCount: log.sets.length,
            reps: hold == null ? reps : 0,
            holdSec: hold ?? 0,
            weightKg: set.weightKg,
            duration: hold == null ? repPeriod(e) * reps : Duration(seconds: hold),
          ),
        );
      }
    }
    if (work.isEmpty) return const [];

    if (session.circuit) {
      // Round one of everything, then round two. The sort has to be stable.
      final order = [for (final (i, w) in work.indexed) (i, w)]
        ..sort((a, b) {
          final round = a.$2.setIndex.compareTo(b.$2.setIndex);
          return round != 0 ? round : a.$1.compareTo(b.$1);
        });
      work.setAll(0, [for (final (_, w) in order) w]);
    }

    final steps = <FollowStep>[work.first.leadIn(FollowPhase.ready, ready)];
    for (final (i, w) in work.indexed) {
      steps.add(w);
      if (i == work.length - 1) break;
      final rest = session.logs[w.exerciseIndex].restSec ?? rests[w.exercise.id] ?? _defaultRest;
      steps.add(
        rest > 0
            ? work[i + 1].leadIn(FollowPhase.rest, Duration(seconds: rest))
            : work[i + 1].leadIn(FollowPhase.ready, ready),
      );
    }
    return steps;
  }

  /// Seconds to hold or keep going for, or null when the move counts reps.
  ///
  /// Routines store a hold's length in `reps`, and the starter plans use 1 to
  /// mean "one hold". Anything too short to be seconds falls back to the
  /// middle of the range the guide suggests ("Hold 20–60s").
  static int? holdSeconds(Exercise e, int reps) {
    final g = ExerciseGuideSeed.byId(e.id);
    if (g == null) return null;
    final range = RegExp(r'(\d+)\s*[–-]\s*(\d+)\s*s\b').firstMatch(g.tempo ?? '');
    if (g.mechanic != Mechanic.isometric && range == null) return null;
    if (reps >= 15) return reps;
    if (range == null) return _defaultHold;
    final mid = (int.parse(range[1]!) + int.parse(range[2]!)) / 2;
    return (mid / 5).round() * 5;
  }

  /// What to write in the log for [seconds] of work: the seconds themselves for
  /// a hold, or roughly how many reps fit at the demo's pace.
  static int repsFor(Exercise e, int seconds) => holdSeconds(e, seconds) != null
      ? seconds
      : (seconds * 1000 / repPeriod(e).inMilliseconds).round().clamp(1, 999);

  static Duration repPeriod(Exercise e) {
    final demo = ExerciseGuideSeed.byId(e.id)?.demo;
    final motion = demo == null ? null : ExerciseDemos.byId(demo);
    return motion?.period ?? const Duration(milliseconds: 2800);
  }
}

/// Things worth saying or buzzing about.
sealed class FollowCue {
  const FollowCue();
}

/// A new step began.
class StepCue extends FollowCue {
  const StepCue(this.step, {required this.newExercise});
  final FollowStep step;

  /// True when [step] introduces a move other than the last one done.
  final bool newExercise;
}

/// Three, two, one before a step ends.
class CountdownCue extends FollowCue {
  const CountdownCue(this.seconds);
  final int seconds;
}

/// A rep was finished.
class RepCue extends FollowCue {
  const RepCue(this.rep, this.total, this.period);
  final int rep;
  final int total;
  final Duration period;
}

/// Half of a timed set is behind you.
class HalfwayCue extends FollowCue {
  const HalfwayCue();
}

class FinishedCue extends FollowCue {
  const FinishedCue();
}

/// Runs a [FollowPlan]. Knows nothing about widgets, voices or storage: feed
/// it time with [tick] and it reports through its callbacks.
///
/// Listeners fire when something a person could read changes (a step, a
/// second, a rep, pause), not on every frame. Painters that move every frame
/// listen to [frame] and read [progress].
class FollowEngine extends ChangeNotifier {
  FollowEngine(this.steps, {this.onCue, this.onWorkDone, this.onWorkSkipped})
    : assert(steps.isNotEmpty);

  final List<FollowStep> steps;
  final void Function(FollowCue cue)? onCue;

  /// A set was completed, and how long it actually took.
  final void Function(FollowStep step, Duration took)? onWorkDone;
  final void Function(FollowStep step)? onWorkSkipped;

  final ValueNotifier<int> frame = ValueNotifier(0);

  int _index = 0;
  Duration _elapsed = Duration.zero;
  Duration _extra = Duration.zero;
  bool _paused = false;
  bool _done = false;

  int get index => _index;
  FollowStep get step => steps[_index];
  FollowPhase get phase => _done ? FollowPhase.done : step.phase;
  bool get paused => _paused;
  bool get isDone => _done;
  Duration get elapsed => _elapsed;
  Duration get length => step.duration + _extra;

  bool get _counting => step.phase == FollowPhase.work && step.counted;

  /// Whole seconds left, rounded up so the last number shown is 1.
  int get secondsLeft => ((length - _elapsed).inMilliseconds / 1000).ceil().clamp(0, 1 << 30);

  /// 0 to 1 through the current step.
  double get progress => (_elapsed.inMicroseconds / length.inMicroseconds).clamp(0.0, 1.0);

  /// Reps finished in the current set.
  int get repsDone =>
      _counting ? (_elapsed.inMicroseconds ~/ step.loop.inMicroseconds).clamp(0, step.reps) : 0;

  /// 0 to 1 through the current rep, so the demo moves in time with the count.
  double get repPhase {
    final loop = step.loop.inMicroseconds;
    return (_elapsed.inMicroseconds % loop) / loop;
  }

  int get workTotal => _works(steps);
  int get workPassed => _done ? workTotal : _works(steps.take(_index));

  static int _works(Iterable<FollowStep> s) => s.where((x) => x.phase == FollowPhase.work).length;

  /// Announces the first step. Call once something is listening for cues.
  void start() => _announce();

  void tick(Duration dt) {
    if (_paused || _done || dt <= Duration.zero) return;
    final secBefore = secondsLeft;
    final repBefore = repsDone;
    final halfBefore = progress >= 0.5;

    _elapsed += dt;
    frame.value++;

    if (_elapsed >= length) {
      if (_counting) onCue?.call(RepCue(step.reps, step.reps, step.loop));
      _finishStep();
      return;
    }

    if (repsDone != repBefore) {
      onCue?.call(RepCue(repsDone, step.reps, step.loop));
      notifyListeners();
    } else if (secondsLeft != secBefore) {
      if (!_counting && secondsLeft <= 3 && length.inSeconds > 5) {
        onCue?.call(CountdownCue(secondsLeft));
      }
      notifyListeners();
    }

    if (!halfBefore &&
        progress >= 0.5 &&
        step.phase == FollowPhase.work &&
        !step.counted &&
        length.inSeconds >= 30) {
      onCue?.call(const HalfwayCue());
    }
  }

  void togglePause() {
    if (_done) return;
    _paused = !_paused;
    notifyListeners();
  }

  void pause() {
    if (!_paused) togglePause();
  }

  /// "Set done" during a set, "skip" during a rest.
  void finishEarly() {
    if (!_done) _finishStep();
  }

  /// Moves on without logging the set.
  void skipSet() {
    if (_done || step.phase != FollowPhase.work) return;
    onWorkSkipped?.call(step);
    _advance();
  }

  /// Restarts this step, or goes to the one before if it has only just begun.
  void back() {
    if (_done) return;
    if (_elapsed < const Duration(seconds: 2) && _index > 0) _index--;
    _begin();
  }

  void addRest(Duration d) {
    if (_done || step.phase == FollowPhase.work) return;
    _extra += d;
    frame.value++;
    notifyListeners();
  }

  void _finishStep() {
    if (step.phase == FollowPhase.work) onWorkDone?.call(step, _elapsed);
    _advance();
  }

  void _advance() {
    if (_index == steps.length - 1) {
      _done = true;
      _paused = false;
      onCue?.call(const FinishedCue());
      frame.value++;
      notifyListeners();
    } else {
      _index++;
      _begin();
    }
  }

  void _begin() {
    _elapsed = Duration.zero;
    _extra = Duration.zero;
    _paused = false;
    _announce();
    frame.value++;
    notifyListeners();
  }

  void _announce() {
    final before = steps.take(_index).where((s) => s.phase == FollowPhase.work).lastOrNull;
    onCue?.call(StepCue(step, newExercise: before?.exercise.id != step.exercise.id));
  }

  @override
  void dispose() {
    frame.dispose();
    super.dispose();
  }
}
