import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../core/widgets/gd_stats.dart';
import '../../../data/models/workout.dart';
import '../../../data/repositories/local_store.dart';
import '../../../services/demo/exercise_demo.dart';
import '../../../services/training/follow_engine.dart';
import '../../../services/voice/voice_coach.dart';
import '../../devices/presentation/heart_widgets.dart';
import '../../devices/providers/heart_provider.dart';
import '../providers/workout_provider.dart';
import 'exercise_detail_screen.dart';

const _grey = AppColors.darkTextMid;

/// The hands-free player: it shows the move, counts for you, rests you, and
/// logs each set as it ends.
///
/// The whole screen is the signal, so it reads from the floor across a room:
/// lime is "get ready", black is "work", pink is "rest".
///
/// It drives the same active session as the set logger, so leaving keeps
/// everything done so far and either screen can carry on from the other.
class FollowAlongScreen extends ConsumerStatefulWidget {
  const FollowAlongScreen({super.key});

  @override
  ConsumerState<FollowAlongScreen> createState() => _FollowAlongScreenState();
}

class _FollowAlongScreenState extends ConsumerState<FollowAlongScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  FollowEngine? _engine;
  Ticker? _ticker;
  Duration _last = Duration.zero;

  /// 0..1 through the current rep, for the demo figure.
  final _phase = ValueNotifier<double>(0);

  late final VoiceCoach _voice;
  bool _finishing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _voice = ref.read(voiceCoachProvider)
      ..muted = ref.read(localStoreProvider).getBool(LocalStore.kVoiceMuted);

    final session = ref.read(activeWorkoutProvider);
    if (session == null) return;
    Future.microtask(() {
      if (mounted) ref.read(heartProvider.notifier).begin(session.id);
    });
    final routine = ref.read(routinesProvider).where((r) => r.id == session.routineId).firstOrNull;
    final steps = FollowPlan.build(
      session,
      lookup: ref.read(workoutRepositoryProvider).exercise,
      rests: {
        for (final e in routine?.exercises ?? const <RoutineExercise>[]) e.exerciseId: e.restSec,
      },
    );
    if (steps.isEmpty) return;

    _engine = FollowEngine(steps, onCue: _onCue, onWorkDone: _logSet, onWorkSkipped: _skipped)
      ..start();
    _ticker = createTicker(_onTick)..start();
    _keepAwake(true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.dispose();
    _engine?.dispose();
    _phase.dispose();
    _voice.stop();
    _keepAwake(false);
    super.dispose();
  }

  /// A call or a lock screen mid-set should not eat the set.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _engine?.pause();
      _voice.stop();
    }
  }

  static Future<void> _keepAwake(bool on) async {
    try {
      await WakelockPlus.toggle(enable: on);
    } catch (_) {
      // Not supported here. The screen may dim; the workout still runs.
    }
  }

  void _onTick(Duration now) {
    // A stalled frame must not skip through a set.
    const cap = Duration(milliseconds: 500);
    final dt = now - _last;
    _last = now;
    final e = _engine!;
    e.tick(dt > cap ? cap : dt);
    if (!e.isDone && !e.paused) _phase.value = e.repPhase;
  }

  void _onCue(FollowCue cue) {
    _voice.cue(cue);
    switch (cue) {
      case StepCue():
        HapticFeedback.heavyImpact();
      case CountdownCue():
        HapticFeedback.lightImpact();
      case FinishedCue():
        HapticFeedback.heavyImpact();
        _finish();
      case RepCue() || HalfwayCue():
        break;
    }
  }

  /// Saving is in flight when the next step starts, so the last one is kept
  /// for [_finish] to wait on.
  Future<void> _saving = Future.value();

  void _logSet(FollowStep s, Duration took) {
    final n = ref.read(activeWorkoutProvider.notifier);
    _saving = s.minutes
        ? n.setCardioMinutes(s.exerciseIndex, (took.inSeconds / 60).round())
        : n.editSet(s.exerciseIndex, s.setIndex, done: true);
  }

  void _skipped(FollowStep s) {
    // Cardio minutes are filled in from the plan, so a skip has to clear them.
    if (s.minutes) {
      _saving = ref.read(activeWorkoutProvider.notifier).setCardioMinutes(s.exerciseIndex, 0);
    }
  }

  Future<void> _finish() async {
    if (_finishing) return;
    _finishing = true;
    await _saving;
    if (!mounted) return;
    final n = ref.read(activeWorkoutProvider.notifier);
    final s = ref.read(activeWorkoutProvider);
    if (s == null || (s.totalSets == 0 && s.logs.every((l) => l.durationMin == 0))) {
      await n.discard();
      if (mounted) context.pop();
      return;
    }
    final finished = await n.finish();
    if (finished != null && mounted) {
      context.pushReplacement(Routes.workoutComplete, extra: finished);
    }
  }

  Future<void> _leave() async {
    final e = _engine;
    if (e == null || e.isDone) return context.pop();
    final wasPaused = e.paused;
    e.pause();
    _voice.stop();
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave the workout?'),
        content: const Text(
          'The sets you finished are saved. Tap the bar at the bottom of the app to carry on later.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, 'leave'), child: const Text('Leave')),
          TextButton(
            onPressed: () => Navigator.pop(context, 'list'),
            child: const Text('Open set list'),
          ),
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Keep going')),
        ],
      ),
    );
    if (!mounted) return;
    switch (choice) {
      case 'leave':
        context.pop();
      case 'list':
        context.pushReplacement(Routes.activeWorkout);
      default:
        if (!wasPaused) e.togglePause();
    }
  }

  void _toggleVoice() {
    setState(() => _voice.muted = !_voice.muted);
    if (_voice.muted) _voice.stop();
    ref.read(localStoreProvider).putBool(LocalStore.kVoiceMuted, _voice.muted);
  }

  @override
  Widget build(BuildContext context) {
    final e = _engine;
    if (e == null) {
      return Scaffold(
        appBar: AppBar(),
        body: GdEmptyState(
          icon: Icons.check_circle_rounded,
          title: 'Nothing left to follow',
          message: 'Every set in this workout is done, or no workout is running.',
          action: GdButton(
            label: 'Go back',
            onPressed: () => context.canPop() ? context.pop() : context.go(Routes.workout),
          ),
        ),
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.space): e.togglePause,
          const SingleActivator(LogicalKeyboardKey.arrowRight): e.finishEarly,
          const SingleActivator(LogicalKeyboardKey.arrowLeft): e.back,
        },
        child: Focus(
          autofocus: true,
          child: ListenableBuilder(listenable: e, builder: (context, _) => _player(e)),
        ),
      ),
    );
  }

  Widget _player(FollowEngine e) {
    final look = _Look.of(e.phase);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: look.flooded ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: AnimatedContainer(
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          color: look.bg,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, Gap.sm, 20, 20),
              child: Column(
                children: [
                  _TopBar(
                    engine: e,
                    look: look,
                    muted: _voice.muted,
                    onClose: _leave,
                    onVoice: _toggleVoice,
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: HeartChip(color: look.fg),
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, box) =>
                          _Stage(engine: e, look: look, phase: _phase, box: box),
                    ),
                  ),
                  Gap.h16,
                  _Controls(engine: e, look: look),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Colours for one phase. Fixed rather than themed: the flood of colour is the
/// message, in light mode too.
class _Look {
  const _Look({required this.bg, required this.fg, required this.ring, required this.track});

  const _Look.flood(this.bg)
    : fg = Colors.black,
      ring = Colors.black,
      track = const Color(0x26000000);

  final Color bg;
  final Color fg;
  final Color ring;
  final Color track;

  bool get flooded => bg != Colors.black;

  static _Look of(FollowPhase p) => switch (p) {
    FollowPhase.ready => const _Look.flood(AppColors.lime),
    FollowPhase.rest => const _Look.flood(AppColors.pink),
    _ => const _Look(
      bg: Colors.black,
      fg: Colors.white,
      ring: AppColors.lime,
      track: AppColors.darkStroke,
    ),
  };
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.engine,
    required this.look,
    required this.muted,
    required this.onClose,
    required this.onVoice,
  });

  final FollowEngine engine;
  final _Look look;
  final bool muted;
  final VoidCallback onClose;
  final VoidCallback onVoice;

  @override
  Widget build(BuildContext context) {
    final passed = engine.workPassed, total = engine.workTotal;
    return Row(
      children: [
        IconButton(
          tooltip: 'Leave',
          onPressed: onClose,
          icon: Icon(Icons.close_rounded, color: look.fg),
        ),
        Gap.w8,
        Expanded(
          child: Semantics(
            label: '$passed of $total sets done',
            child: ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: passed / total,
                minHeight: 6,
                color: look.ring,
                backgroundColor: look.track,
              ),
            ),
          ),
        ),
        Gap.w12,
        ExcludeSemantics(
          child: Text('$passed/$total', style: AppType.metric(15, c: look.fg)),
        ),
        Gap.w4,
        IconButton(
          tooltip: muted ? 'Turn voice on' : 'Turn voice off',
          onPressed: onVoice,
          icon: Icon(muted ? Icons.volume_off_rounded : Icons.volume_up_rounded, color: look.fg),
        ),
      ],
    );
  }
}

/// Picture and words. Stacked on a tall screen, side by side on a wide one.
class _Stage extends StatelessWidget {
  const _Stage({required this.engine, required this.look, required this.phase, required this.box});

  final FollowEngine engine;
  final _Look look;
  final ValueNotifier<double> phase;
  final BoxConstraints box;

  @override
  Widget build(BuildContext context) {
    final wide = box.maxWidth > box.maxHeight * 1.15;
    final picture = look.flooded
        ? _Countdown(engine: engine, look: look)
        : _WorkRing(engine: engine, look: look, phase: phase);
    final words = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 520),
      child: look.flooded ? _NextUp(engine: engine) : _WorkWords(engine: engine),
    );

    if (wide) {
      return Row(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(Gap.lg),
              child: Center(child: picture),
            ),
          ),
          Gap.w24,
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                // A laptop or TV is read from further away than a phone.
                child: MediaQuery.withClampedTextScaling(
                  minScaleFactor: (box.maxHeight / 400).clamp(1.0, 1.7),
                  child: words,
                ),
              ),
            ),
          ),
        ],
      );
    }
    return Column(
      children: [
        Gap.h12,
        Expanded(
          child: Center(
            child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560), child: picture),
          ),
        ),
        Gap.h16,
        words,
      ],
    );
  }
}

/// The figure inside the ring that closes as the set runs out.
class _WorkRing extends StatelessWidget {
  const _WorkRing({required this.engine, required this.look, required this.phase});

  final FollowEngine engine;
  final _Look look;
  final ValueNotifier<double> phase;

  @override
  Widget build(BuildContext context) {
    final g = engine.step.guide;
    return AspectRatio(
      aspectRatio: 1,
      child: CustomPaint(
        painter: _Ring(engine: engine, look: look, width: 10),
        child: LayoutBuilder(
          builder: (context, c) => Padding(
            padding: EdgeInsets.all(c.maxWidth * 0.12),
            child: g == null
                ? Icon(Icons.fitness_center_rounded, size: c.maxWidth * 0.3, color: look.fg)
                : Theme(
                    // The stage is black in light mode too.
                    data: AppTheme.dark,
                    child: ExerciseDemo(
                      key: ValueKey(g.demo),
                      demoId: g.demo,
                      primary: g.primary,
                      secondary: g.secondary,
                      accent: AppColors.pink,
                      drive: phase,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _WorkWords extends StatelessWidget {
  const _WorkWords({required this.engine});

  final FollowEngine engine;

  @override
  Widget build(BuildContext context) {
    final s = engine.step;
    // The rep being done, not the ones finished: nobody counts from zero.
    final rep = math.min(engine.repsDone + 1, math.max(s.reps, 1));
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          s.exercise.name,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppType.display(30, c: Colors.white, h: 1),
        ),
        Gap.h8,
        Text(
          [
            if (!s.minutes) 'Set ${s.setIndex + 1} of ${s.setCount}',
            if (s.weightKg > 0) Fmt.kg(s.weightKg),
            targetSummary(s.exercise, max: 1),
          ].join(', '),
          textAlign: TextAlign.center,
          style: AppType.body(15.5, c: _grey),
        ),
        Gap.h8,
        // The number you glance at. It scales down rather than wrapping.
        Semantics(
          liveRegion: true,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  engine.paused
                      ? 'Paused'
                      : s.counted
                      ? '$rep'
                      : _clock(engine.secondsLeft),
                  style: AppType.metric(72, c: AppColors.lime),
                ),
                if (s.counted && !engine.paused) ...[
                  Gap.w12,
                  Text('of ${s.reps}', style: AppType.display(24, c: _grey)),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Ready and rest: big seconds inside an emptying ring.
class _Countdown extends StatelessWidget {
  const _Countdown({required this.engine, required this.look});

  final FollowEngine engine;
  final _Look look;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: CustomPaint(
        painter: _Ring(engine: engine, look: look, width: 14),
        child: LayoutBuilder(
          builder: (context, c) => Padding(
            padding: EdgeInsets.all(c.maxWidth * 0.14),
            child: FittedBox(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    engine.paused
                        ? 'Paused'
                        : engine.phase == FollowPhase.rest
                        ? 'Rest'
                        : 'Get ready',
                    style: AppType.display(20, c: look.fg),
                  ),
                  Text(_clock(engine.secondsLeft), style: AppType.metric(88, c: look.fg)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NextUp extends StatelessWidget {
  const _NextUp({required this.engine});

  final FollowEngine engine;

  @override
  Widget build(BuildContext context) {
    final s = engine.step;
    final g = s.guide;
    return Container(
      padding: const EdgeInsets.all(Gap.md),
      decoration: const BoxDecoration(color: Colors.black, borderRadius: Radii.rLg),
      child: Row(
        children: [
          SizedBox(
            width: 104,
            height: 104,
            child: g == null
                ? const Icon(Icons.fitness_center_rounded, color: Colors.white, size: 40)
                : Theme(
                    data: AppTheme.dark,
                    child: ExerciseDemo(
                      key: ValueKey(g.demo),
                      demoId: g.demo,
                      primary: g.primary,
                      secondary: g.secondary,
                      accent: AppColors.pink,
                    ),
                  ),
          ),
          Gap.w16,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Next', style: AppType.body(13.5, c: _grey)),
                Text(
                  s.exercise.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.display(22, c: Colors.white, h: 1),
                ),
                Gap.h4,
                Text(
                  [
                    if (!s.minutes) 'Set ${s.setIndex + 1} of ${s.setCount}',
                    if (s.counted)
                      '${s.reps} reps'
                    else if (s.holdSec < 60)
                      '${s.holdSec} seconds'
                    else
                      '${_clock(s.holdSec)} min',
                    if (s.weightKg > 0) Fmt.kg(s.weightKg),
                  ].join(', '),
                  style: AppType.body(14, c: Colors.white),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({required this.engine, required this.look});

  final FollowEngine engine;
  final _Look look;

  @override
  Widget build(BuildContext context) {
    final work = !look.flooded;

    Widget round(IconData icon, String tip, VoidCallback onTap) => Tooltip(
      message: tip,
      child: Material(
        color: work ? AppColors.darkSurfaceHi : Colors.black,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.square(
            dimension: 58,
            child: Icon(icon, size: 26, color: Colors.white, semanticLabel: tip),
          ),
        ),
      ),
    );

    final main = Material(
      color: work ? AppColors.lime : Colors.black,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: engine.finishEarly,
        child: Container(
          height: 58,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: Gap.md),
          child: FittedBox(
            child: Text(
              work
                  ? 'Set done'
                  : engine.phase == FollowPhase.rest
                  ? 'Skip rest'
                  : 'Start now',
              style: AppType.body(16.5, w: FontWeight.w700, c: work ? Colors.black : Colors.white),
            ),
          ),
        ),
      ),
    );

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 520),
      child: Row(
        children: [
          round(Icons.replay_rounded, 'Go back', engine.back),
          Gap.w8,
          round(
            engine.paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
            engine.paused ? 'Resume' : 'Pause',
            engine.togglePause,
          ),
          Gap.w8,
          Expanded(child: main),
          Gap.w8,
          if (work)
            round(Icons.skip_next_rounded, 'Skip this set', engine.skipSet)
          else
            round(
              Icons.more_time_rounded,
              'Add 15 seconds',
              () => engine.addRest(const Duration(seconds: 15)),
            ),
        ],
      ),
    );
  }
}

class _Ring extends CustomPainter {
  _Ring({required this.engine, required this.look, required this.width})
    : super(repaint: engine.frame);

  final FollowEngine engine;
  final _Look look;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(width / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = look.track;
    canvas.drawOval(rect, paint);

    // Work fills up, rest drains away.
    final sweep = look.flooded ? 1 - engine.progress : engine.progress;
    if (sweep <= 0) return;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      sweep * math.pi * 2,
      false,
      paint
        ..color = look.ring
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _Ring old) => old.look != look || old.engine != engine;
}

String _clock(int s) => s < 60 ? '$s' : '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
