import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_x.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../core/widgets/gd_card.dart';
import '../../../data/models/exercise.dart';
import '../../../data/models/workout.dart';
import '../../devices/presentation/heart_widgets.dart';
import '../../devices/providers/heart_provider.dart';
import '../providers/workout_provider.dart';
import 'exercise_detail_screen.dart';
import '../../../core/feedback/fx.dart';

/// The set logger. Every tap writes straight through to disk, so a crash or a
/// phone call mid-session never costs the sets already done.
class ActiveWorkoutScreen extends ConsumerStatefulWidget {
  const ActiveWorkoutScreen({super.key});

  @override
  ConsumerState<ActiveWorkoutScreen> createState() => _ActiveWorkoutScreenState();
}

class _ActiveWorkoutScreenState extends ConsumerState<ActiveWorkoutScreen> {
  Timer? _ticker;
  Timer? _restTimer;
  int _restRemaining = 0;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      final id = mounted ? ref.read(activeWorkoutProvider)?.id : null;
      if (id != null) ref.read(heartProvider.notifier).begin(id);
    });
    // Drives the elapsed-time header.
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _restTimer?.cancel();
    super.dispose();
  }

  void _startRest(int seconds) {
    _restTimer?.cancel();
    setState(() => _restRemaining = seconds);
    _restTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _restRemaining--);
      if (_restRemaining <= 0) {
        t.cancel();
        Fx.restDone();
      } else if (_restRemaining <= 3) {
        Fx.countdown();
      }
    });
  }

  Future<void> _finish() async {
    final session = ref.read(activeWorkoutProvider);
    if (session == null) return;

    if (session.totalSets == 0) {
      final discard = await _confirm(
        'Nothing logged',
        'You have not completed a set. Discard this session?',
        confirmLabel: 'Discard',
      );
      if (discard == true) {
        await ref.read(activeWorkoutProvider.notifier).discard();
        if (mounted) context.pop();
      }
      return;
    }

    final finished = await ref.read(activeWorkoutProvider.notifier).finish();
    if (finished != null && mounted) {
      context.pushReplacement(Routes.workoutComplete, extra: finished);
    }
  }

  Future<bool?> _confirm(String title, String message, {String confirmLabel = 'Confirm'}) {
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surfaceHi,
        title: Text(title, style: Theme.of(context).textTheme.headlineSmall),
        content: Text(message, style: Theme.of(context).textTheme.bodyMedium),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(confirmLabel, style: TextStyle(color: AppColors.pinkInk)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(activeWorkoutProvider);
    final resolved = ref.watch(activeResolvedProvider);

    if (session == null) {
      return const Scaffold(body: Center(child: Text('No active workout.')));
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        // Leaving keeps the session alive — the shell's resume bar brings it back.
        if (!didPop) context.pop();
      },
      child: Scaffold(
        body: Column(
          children: [
            _Header(session: session, onClose: () => context.pop(), onFinish: _finish),
            if (_restRemaining > 0) _RestBanner(seconds: _restRemaining),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.lg, Gap.lg, 120),
                children: [
                  for (var i = 0; i < resolved.length; i++) ...[
                    _ExerciseBlock(
                      index: i,
                      exercise: resolved[i].exercise,
                      log: resolved[i].log,
                      onRest: _startRest,
                    ),
                    Gap.h16,
                  ],
                  GdButton(
                    label: 'Add exercise',
                    icon: Icons.add_rounded,
                    style: GdButtonStyle.secondary,
                    expanded: true,
                    onPressed: () async {
                      final id = await context.push<String>(Routes.exercisePicker);
                      if (id != null) {
                        await ref.read(activeWorkoutProvider.notifier).addExercise(id);
                      }
                    },
                  ),
                  Gap.h12,
                  GdButton(
                    label: 'Discard workout',
                    icon: Icons.delete_outline_rounded,
                    style: GdButtonStyle.danger,
                    expanded: true,
                    onPressed: () async {
                      final ok = await _confirm(
                        'Discard workout?',
                        'Every set you logged in this session will be deleted.',
                        confirmLabel: 'Discard',
                      );
                      if (ok == true) {
                        await ref.read(activeWorkoutProvider.notifier).discard();
                        if (context.mounted) context.pop();
                      }
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.session, required this.onClose, required this.onFinish});

  final WorkoutSession session;
  final VoidCallback onClose;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.lg),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.stroke)),
      ),
      child: SafeArea(
        bottom: false,
        minimum: const EdgeInsets.only(top: Gap.md),
        child: Column(
          children: [
            Row(
              children: [
                GdIconButton(icon: Icons.keyboard_arrow_down_rounded, onPressed: onClose),
                Gap.w12,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(session.title, style: AppType.display(18, w: FontWeight.w800)),
                      Text('In progress', style: AppType.label(c: AppColors.limeInk)),
                    ],
                  ),
                ),
                GdIconButton(
                  icon: Icons.slideshow_rounded,
                  tooltip: 'Follow along',
                  onPressed: session.logs.isEmpty
                      ? null
                      : () => context.pushReplacement(Routes.followAlong),
                ),
                Gap.w8,
                GdButton(
                  label: 'Finish',
                  icon: Icons.check_rounded,
                  compact: true,
                  onPressed: onFinish,
                ),
              ],
            ),
            Gap.h16,
            Row(
              children: [
                _HeaderStat(
                  label: 'Elapsed',
                  value: Dates.stopwatch(session.duration),
                  color: AppColors.limeInk,
                ),
                _HeaderStat(
                  label: 'Volume',
                  value: Fmt.kg(session.totalVolume, compactStyle: true),
                  color: AppColors.textHi,
                ),
                _HeaderStat(label: 'Sets', value: '${session.totalSets}', color: AppColors.textHi),
                _HeaderStat(
                  label: 'Burn',
                  value: Fmt.int0(session.caloriesBurned),
                  color: AppColors.pinkInk,
                ),
              ],
            ),
            const _HeartLine(),
          ],
        ),
      ),
    );
  }
}

/// Live heart rate, or a way to get it.
class _HeartLine extends ConsumerWidget {
  const _HeartLine();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final heart = ref.watch(heartProvider);
    return Padding(
      padding: const EdgeInsets.only(top: Gap.md),
      child: InkWell(
        borderRadius: Radii.rSm,
        onTap: () => context.push(Routes.devices),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.sm, vertical: Gap.xs),
          child: heart.sensor != null && heart.link != SensorLink.off
              ? HeartChip(color: AppColors.pinkInk)
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.favorite_border_rounded, size: 16, color: AppColors.textMid),
                    Gap.w8,
                    Text(
                      heart.sensor == null ? 'Add a heart-rate sensor' : 'Sensor not connected',
                      style: AppType.body(13, c: AppColors.textMid),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _HeaderStat extends StatelessWidget {
  const _HeaderStat({required this.label, required this.value, required this.color});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(label, style: AppType.label()),
          Gap.h4,
          Text(value, style: AppType.metric(18, c: color)),
        ],
      ),
    );
  }
}

class _RestBanner extends StatelessWidget {
  const _RestBanner({required this.seconds});

  final int seconds;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: Gap.md),
      color: AppColors.pink,
      child: Text(
        'Rest ${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}',
        textAlign: TextAlign.center,
        style: AppType.metric(20, c: AppColors.onAccent),
      ),
    );
  }
}

/// One exercise: its set table, plus the controls to grow or trim it.
class _ExerciseBlock extends ConsumerWidget {
  /// The new estimated one-rep max when [set] beats every earlier session and
  /// every other set of this exercise today, or null. A first ever session of
  /// a lift sets no record here; the summary screen still counts it.
  double? _beatsRecord(WidgetRef ref, SetLog set, int setIndex) {
    final value = set.estimated1RM;
    final session = ref.read(activeWorkoutProvider);
    if (value <= 0 || session == null) return null;
    final history = ref.read(sessionsProvider).where((x) => x.id != session.id).toList();
    final before = ref
        .read(workoutRepositoryProvider)
        .bestOneRepMaxes(history, before: session.startedAt)[log.exerciseId];
    if (before == null || value <= before + 0.01) return null;
    for (var i = 0; i < log.sets.length; i++) {
      final other = log.sets[i];
      if (i != setIndex && other.done && other.estimated1RM >= value - 0.01) return null;
    }
    return value;
  }

  const _ExerciseBlock({
    required this.index,
    required this.exercise,
    required this.log,
    required this.onRest,
  });

  final int index;
  final Exercise exercise;
  final ExerciseLog log;
  final ValueChanged<int> onRest;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(activeWorkoutProvider.notifier);

    return GdCard(
      padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.lg, Gap.lg, Gap.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Tap the demo for the full guide: animation, muscles, steps.
              Tooltip(
                message: 'How to do it',
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => openExerciseGuide(context, exercise.id),
                  child: ExerciseThumb(exercise: exercise, size: 56, playing: true),
                ),
              ),
              Gap.w12,
              Expanded(
                child: InkWell(
                  borderRadius: Radii.rSm,
                  onTap: () => openExerciseGuide(context, exercise.id),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        exercise.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        targetSummary(exercise),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.body(12, w: FontWeight.w700, c: AppColors.pinkInk),
                      ),
                    ],
                  ),
                ),
              ),
              PopupMenuButton<String>(
                icon: Icon(Icons.more_horiz_rounded, color: AppColors.textLow),
                color: AppColors.surfaceHi,
                onSelected: (value) {
                  if (value == 'remove') notifier.removeExercise(index);
                  if (value == 'guide') openExerciseGuide(context, exercise.id);
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'guide',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.play_circle_outline_rounded),
                      title: Text('How to do it'),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'remove',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.delete_outline_rounded),
                      title: Text('Remove exercise'),
                    ),
                  ),
                ],
              ),
            ],
          ),
          Gap.h12,
          if (exercise.isCardio && log.workSec == 0)
            _CardioRow(
              minutes: log.durationMin,
              onChanged: (m) => notifier.setCardioMinutes(index, m),
            )
          else ...[
            Row(
              children: [
                SizedBox(width: 28, child: Text('Set', style: AppType.label())),
                Expanded(child: Text('KG', style: AppType.label())),
                Expanded(child: Text('Reps', style: AppType.label())),
                const SizedBox(width: 44),
              ],
            ),
            Gap.h8,
            for (var s = 0; s < log.sets.length; s++)
              _SetRow(
                number: s + 1,
                set: log.sets[s],
                onWeight: (v) => notifier.editSet(index, s, weightKg: v),
                onReps: (v) => notifier.editSet(index, s, reps: v),
                onToggle: () {
                  final next = !log.sets[s].done;
                  notifier.editSet(index, s, done: next);
                  if (next) {
                    final best = _beatsRecord(ref, log.sets[s], s);
                    if (best != null) {
                      Fx.pr();
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          SnackBar(
                            content: Text(
                              'New best on ${exercise.name}: about ${Fmt.int0(best)} kg for one rep',
                            ),
                          ),
                        );
                    } else {
                      Fx.setDone();
                    }
                    onRest(log.restSec ?? 90);
                  }
                },
                onDelete: log.sets.length > 1 ? () => notifier.removeSet(index, s) : null,
              ),
            Gap.h4,
            TextButton.icon(
              onPressed: () => notifier.addSet(index),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add set'),
              style: TextButton.styleFrom(foregroundColor: AppColors.limeInk),
            ),
          ],
        ],
      ),
    );
  }
}

class _SetRow extends StatelessWidget {
  const _SetRow({
    required this.number,
    required this.set,
    required this.onWeight,
    required this.onReps,
    required this.onToggle,
    this.onDelete,
  });

  final int number;
  final SetLog set;
  final ValueChanged<double> onWeight;
  final ValueChanged<int> onReps;
  final VoidCallback onToggle;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: ValueKey('set-$number-${set.hashCode}'),
      direction: onDelete == null ? DismissDirection.none : DismissDirection.endToStart,
      onDismissed: (_) => onDelete?.call(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: Gap.lg),
        color: AppColors.tint(AppColors.pink),
        child: Icon(Icons.delete_outline_rounded, color: AppColors.pinkInk),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: Gap.sm),
        padding: const EdgeInsets.symmetric(vertical: 2),
        decoration: BoxDecoration(
          color: set.done ? AppColors.tint(AppColors.lime) : Colors.transparent,
          borderRadius: Radii.rSm,
        ),
        child: Row(
          children: [
            SizedBox(
              width: 28,
              child: Text(
                '$number',
                style: AppType.body(13, w: FontWeight.w800, c: AppColors.textMid),
              ),
            ),
            Expanded(
              child: _NumberField(value: set.weightKg, onChanged: onWeight, allowDecimal: true),
            ),
            Gap.w8,
            Expanded(
              child: _NumberField(value: set.reps.toDouble(), onChanged: (v) => onReps(v.round())),
            ),
            SizedBox(
              width: 44,
              child: IconButton(
                onPressed: onToggle,
                icon: Icon(
                  set.done ? Icons.check_circle_rounded : Icons.circle_outlined,
                  color: set.done ? AppColors.limeInk : AppColors.textLow,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Inline numeric field that keeps its own controller so typing never fights
/// the provider rebuilding above it.
class _NumberField extends StatefulWidget {
  const _NumberField({required this.value, required this.onChanged, this.allowDecimal = false});

  final double value;
  final ValueChanged<double> onChanged;
  final bool allowDecimal;

  @override
  State<_NumberField> createState() => _NumberFieldState();
}

class _NumberFieldState extends State<_NumberField> {
  late final TextEditingController _c;
  late final FocusNode _focus;

  String get _text => widget.allowDecimal
      ? (widget.value % 1 == 0 ? widget.value.toStringAsFixed(0) : widget.value.toString())
      : widget.value.round().toString();

  @override
  void initState() {
    super.initState();
    _c = TextEditingController(text: _text);
    _focus = FocusNode()
      ..addListener(() {
        if (_focus.hasFocus) {
          _c.selection = TextSelection(baseOffset: 0, extentOffset: _c.text.length);
        }
      });
  }

  @override
  void didUpdateWidget(covariant _NumberField old) {
    super.didUpdateWidget(old);
    // Only pull in external changes while the user is not editing.
    if (!_focus.hasFocus && old.value != widget.value) _c.text = _text;
  }

  @override
  void dispose() {
    _c.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _c,
      focusNode: _focus,
      keyboardType: TextInputType.numberWithOptions(decimal: widget.allowDecimal),
      textAlign: TextAlign.center,
      style: AppType.body(15, w: FontWeight.w700, c: AppColors.textHi),
      decoration: const InputDecoration(
        isDense: true,
        contentPadding: EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      ),
      onChanged: (v) => widget.onChanged(double.tryParse(v) ?? 0),
    );
  }
}

class _CardioRow extends StatelessWidget {
  const _CardioRow({required this.minutes, required this.onChanged});

  final int minutes;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text('$minutes min', style: AppType.metric(24, c: AppColors.pinkInk)),
        const Spacer(),
        for (final step in [5, 10]) ...[
          GdButton(
            label: '+$step',
            style: GdButtonStyle.secondary,
            compact: true,
            onPressed: () => onChanged(minutes + step),
          ),
          Gap.w8,
        ],
        GdButton(
          label: 'Reset',
          style: GdButtonStyle.ghost,
          compact: true,
          onPressed: () => onChanged(0),
        ),
      ],
    );
  }
}
