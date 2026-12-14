import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_x.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../core/widgets/gd_card.dart';
import '../../../core/widgets/gd_stats.dart';
import '../../../data/models/exercise.dart';
import '../../../data/models/workout.dart';
import '../providers/workout_provider.dart';
import 'exercise_detail_screen.dart';
import 'gear_picker.dart';
import 'workout_screen.dart';

/// Build a routine: name it, schedule it, and set the prescription for each
/// movement. Edits save immediately — there is no separate "save" step to lose.
class RoutineEditorScreen extends ConsumerStatefulWidget {
  const RoutineEditorScreen({super.key, required this.routineId});

  final String routineId;

  @override
  ConsumerState<RoutineEditorScreen> createState() => _RoutineEditorScreenState();
}

class _RoutineEditorScreenState extends ConsumerState<RoutineEditorScreen> {
  late final TextEditingController _name;
  late final TextEditingController _note;

  Routine? get _routine =>
      ref.read(routinesProvider).where((r) => r.id == widget.routineId).firstOrNull;

  @override
  void initState() {
    super.initState();
    final r = _routine;
    _name = TextEditingController(text: r?.name ?? '');
    _note = TextEditingController(text: r?.note ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save(Routine Function(Routine) mutate) {
    final r = _routine;
    if (r == null) return;
    ref.read(routinesProvider.notifier).replace(mutate(r));
  }

  @override
  Widget build(BuildContext context) {
    final routine = ref.watch(routinesProvider).where((r) => r.id == widget.routineId).firstOrNull;

    if (routine == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const GdEmptyState(
          icon: Icons.error_outline_rounded,
          title: 'Routine not found',
          message: 'It may have been deleted.',
        ),
      );
    }

    final accent = WorkoutScreen.accentFor(routine.accentIndex);
    final repo = ref.watch(workoutRepositoryProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit routine'),
        actions: [
          IconButton(
            icon: Icon(Icons.delete_outline_rounded, color: AppColors.roseInk),
            onPressed: () async {
              await ref.read(routinesProvider.notifier).remove(routine.id);
              if (context.mounted) context.pop();
            },
          ),
          Gap.w8,
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, 120),
        children: [
          TextField(
            controller: _name,
            style: AppType.display(22, w: FontWeight.w800),
            decoration: const InputDecoration(hintText: 'Routine name'),
            onChanged: (v) => _save((r) => r.copyWith(name: v)),
          ),
          Gap.h12,
          TextField(
            controller: _note,
            maxLines: 2,
            decoration: const InputDecoration(hintText: 'Note to yourself (optional)'),
            onChanged: (v) => _save((r) => r.copyWith(note: v)),
          ),
          Gap.h24,

          Text('SCHEDULE', style: AppType.overline()),
          Gap.h12,
          Row(
            children: [
              for (var d = DateTime.monday; d <= DateTime.sunday; d++) ...[
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      final days = [...routine.weekdays];
                      days.contains(d) ? days.remove(d) : days.add(d);
                      _save((r) => r.copyWith(weekdays: days..sort()));
                    },
                    child: Container(
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: routine.weekdays.contains(d)
                            ? accent.withValues(alpha: 0.18)
                            : AppColors.surface,
                        border: Border.all(
                          color: routine.weekdays.contains(d) ? accent : AppColors.stroke,
                        ),
                        borderRadius: Radii.rSm,
                      ),
                      child: Text(
                        Dates.weekdayShort(d),
                        style: AppType.body(
                          13,
                          w: FontWeight.w800,
                          c: routine.weekdays.contains(d) ? accent : AppColors.textLow,
                        ),
                      ),
                    ),
                  ),
                ),
                if (d != DateTime.sunday) Gap.w4,
              ],
            ],
          ),
          Gap.h24,

          GdSectionHeader(
            title: 'Exercises',
            subtitle: '${routine.totalSets} sets · ~${routine.estimatedMinutes} min',
          ),
          GearNotice(routine: routine, padding: const EdgeInsets.only(bottom: Gap.md)),
          if (routine.exercises.isEmpty)
            GdCard(
              child: Text(
                'No exercises yet. Add a few and the estimated time updates as you go.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            )
          else
            for (var i = 0; i < routine.exercises.length; i++) ...[
              _ExerciseRow(
                exercise: repo.exercise(routine.exercises[i].exerciseId),
                exerciseName: repo.exercise(routine.exercises[i].exerciseId)?.name ?? 'Unknown',
                isCardio: repo.exercise(routine.exercises[i].exerciseId)?.isCardio ?? false,
                prescription: routine.exercises[i],
                accent: accent,
                onChanged: (next) {
                  final list = [...routine.exercises];
                  list[i] = next;
                  _save((r) => r.copyWith(exercises: list));
                },
                onRemove: () {
                  final list = [...routine.exercises]..removeAt(i);
                  _save((r) => r.copyWith(exercises: list));
                },
              ),
              Gap.h12,
            ],
          Gap.h8,
          GdButton(
            label: 'Add exercise',
            icon: Icons.add_rounded,
            style: GdButtonStyle.secondary,
            expanded: true,
            onPressed: () async {
              final id = await context.push<String>(Routes.exercisePicker);
              if (id == null) return;
              final current = _routine;
              if (current == null) return;
              _save(
                (r) => r.copyWith(
                  exercises: [
                    ...r.exercises,
                    RoutineExercise(exerciseId: id),
                  ],
                ),
              );
            },
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(Gap.lg),
          child: GdButton(
            label: 'Start this workout',
            icon: Icons.play_arrow_rounded,
            accent: accent,
            expanded: true,
            onPressed: routine.exercises.isEmpty
                ? null
                : () async {
                    await ref.read(activeWorkoutProvider.notifier).start(routine);
                    if (context.mounted) context.pushReplacement(Routes.activeWorkout);
                  },
          ),
        ),
      ),
    );
  }
}

class _ExerciseRow extends StatelessWidget {
  const _ExerciseRow({
    required this.exercise,
    required this.exerciseName,
    required this.isCardio,
    required this.prescription,
    required this.accent,
    required this.onChanged,
    required this.onRemove,
  });

  final Exercise? exercise;
  final String exerciseName;
  final bool isCardio;
  final RoutineExercise prescription;
  final Color accent;
  final ValueChanged<RoutineExercise> onChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return GdCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (exercise != null) ...[
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => openExerciseGuide(context, exercise!.id),
                  child: ExerciseThumb(exercise: exercise!, size: 46),
                ),
                Gap.w12,
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      exerciseName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (exercise != null)
                      Text(
                        targetSummary(exercise!),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.body(
                          11.5,
                          w: FontWeight.w700,
                          c: AppColors.ink(groupColor(exercise!.group)),
                        ),
                      ),
                  ],
                ),
              ),
              if (exercise != null)
                IconButton(
                  tooltip: 'How to do it',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(Icons.info_outline_rounded, size: 19, color: AppColors.textLow),
                  onPressed: () => openExerciseGuide(context, exercise!.id),
                ),
              IconButton(
                tooltip: 'Remove',
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.close_rounded, size: 18, color: AppColors.textLow),
                onPressed: onRemove,
              ),
            ],
          ),
          Gap.h8,
          if (isCardio)
            _Stepper(
              label: 'Minutes',
              value: prescription.durationMin,
              step: 5,
              accent: accent,
              onChanged: (v) => onChanged(prescription.copyWith(durationMin: v)),
            )
          else ...[
            Row(
              children: [
                Expanded(
                  child: _Stepper(
                    label: 'Sets',
                    value: prescription.sets,
                    accent: accent,
                    onChanged: (v) => onChanged(prescription.copyWith(sets: v)),
                  ),
                ),
                Gap.w12,
                Expanded(
                  child: _Stepper(
                    label: 'Reps',
                    value: prescription.reps,
                    accent: accent,
                    onChanged: (v) => onChanged(prescription.copyWith(reps: v)),
                  ),
                ),
              ],
            ),
            Gap.h12,
            Row(
              children: [
                Expanded(
                  child: _Stepper(
                    label: 'Weight (kg)',
                    value: prescription.weightKg.round(),
                    step: 5,
                    accent: accent,
                    onChanged: (v) => onChanged(prescription.copyWith(weightKg: v.toDouble())),
                  ),
                ),
                Gap.w12,
                Expanded(
                  child: _Stepper(
                    label: 'Rest (s)',
                    value: prescription.restSec,
                    step: 15,
                    accent: accent,
                    onChanged: (v) => onChanged(prescription.copyWith(restSec: v)),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.value,
    required this.accent,
    required this.onChanged,
    this.step = 1,
  });

  final String label;
  final int value;
  final int step;
  final Color accent;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label.toUpperCase(), style: AppType.overline()),
        Gap.h4,
        Container(
          decoration: BoxDecoration(
            color: AppColors.surfaceHi,
            borderRadius: Radii.rSm,
            border: Border.all(color: AppColors.stroke),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.remove_rounded, size: 18),
                onPressed: value <= 0 ? null : () => onChanged((value - step).clamp(0, 999)),
              ),
              Text(
                '$value',
                style: AppType.body(15, w: FontWeight.w800, c: accent),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.add_rounded, size: 18),
                onPressed: () => onChanged(value + step),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
