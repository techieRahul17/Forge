import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_x.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../core/widgets/gd_card.dart';
import '../../../core/widgets/gd_stats.dart';
import '../../../data/models/workout.dart';
import '../providers/workout_provider.dart';

/// Build your own week: assign routines to weekdays, Monday through Sunday.
///
/// The schedule lives on `Routine.weekdays` rather than in a separate calendar
/// table, so a plan built here immediately drives the home screen's "today"
/// card and the workout reminder — there is only ever one source of truth for
/// what you are supposed to be doing on a Tuesday.
class WeekPlannerScreen extends ConsumerWidget {
  const WeekPlannerScreen({super.key});

  static const _accents = [
    AppColors.volt,
    AppColors.ember,
    AppColors.plasma,
    AppColors.aqua,
    AppColors.rose,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routines = ref.watch(routinesProvider);
    final today = DateTime.now().weekday;

    final trainingDays = List.generate(7, (i) => i + 1)
        .where((d) => routines.any((r) => r.weekdays.contains(d)))
        .length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My week'),
        actions: [
          GdIconButton(
            icon: Icons.add_rounded,
            tooltip: 'New routine',
            accent: AppColors.volt,
            filled: true,
            onPressed: () => _createRoutine(context, ref),
          ),
          Gap.w16,
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.xxl),
        children: [
          GdCard(
            accent: AppColors.volt,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('$trainingDays training day${trainingDays == 1 ? '' : 's'} a week',
                          style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 2),
                      Text(
                        trainingDays == 0
                            ? 'Nothing scheduled yet. Tap a day to assign a routine.'
                            : '${7 - trainingDays} rest day${7 - trainingDays == 1 ? '' : 's'} — recovery is part of the plan.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Icon(Icons.calendar_month_rounded, color: AppColors.voltInk),
              ],
            ),
          ),
          Gap.h24,

          for (var weekday = 1; weekday <= 7; weekday++) ...[
            _DayCard(
              weekday: weekday,
              isToday: weekday == today,
              routines: routines.where((r) => r.weekdays.contains(weekday)).toList(),
              accent: _accents[(weekday - 1) % _accents.length],
              onEdit: () => _assignSheet(context, ref, weekday, routines),
            ),
            Gap.h12,
          ],

          Gap.h8,
          GdButton(
            label: 'Build a new routine',
            icon: Icons.add_rounded,
            style: GdButtonStyle.secondary,
            expanded: true,
            onPressed: () => _createRoutine(context, ref),
          ),
        ],
      ),
    );
  }

  Future<void> _createRoutine(BuildContext context, WidgetRef ref) async {
    final routine =
        await ref.read(routinesProvider.notifier).createBlank('New routine');
    if (context.mounted) context.push(Routes.routine(routine.id));
  }

  void _assignSheet(
    BuildContext context,
    WidgetRef ref,
    int weekday,
    List<Routine> routines,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => _AssignSheet(
        weekday: weekday,
        routines: routines,
        onToggle: (routine, on) {
          final days = [...routine.weekdays];
          on ? days.add(weekday) : days.remove(weekday);
          ref
              .read(routinesProvider.notifier)
              .replace(routine.copyWith(weekdays: days..sort()));
        },
        onCreate: () async {
          Navigator.of(sheetContext).pop();
          final routine = await ref
              .read(routinesProvider.notifier)
              .createBlank('${Dates.weekdayLabel(weekday)} session');
          // A routine created from a day slot should already be on that day.
          await ref
              .read(routinesProvider.notifier)
              .replace(routine.copyWith(weekdays: [weekday]));
          if (context.mounted) context.push(Routes.routine(routine.id));
        },
      ),
    );
  }
}

class _DayCard extends StatelessWidget {
  const _DayCard({
    required this.weekday,
    required this.isToday,
    required this.routines,
    required this.accent,
    required this.onEdit,
  });

  final int weekday;
  final bool isToday;
  final List<Routine> routines;
  final Color accent;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final rest = routines.isEmpty;
    final minutes = routines.fold(0, (m, r) => m + r.estimatedMinutes);

    return GdCard(
      accent: isToday ? accent : null,
      onTap: onEdit,
      padding: const EdgeInsets.all(Gap.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: rest
                  ? AppColors.surfaceHi
                  : accent.withValues(alpha: AppColors.isDark ? 0.16 : 0.13),
              borderRadius: Radii.rSm,
              border: Border.all(
                color: rest ? AppColors.stroke : accent.withValues(alpha: 0.4),
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              Dates.weekdayLabel(weekday).toUpperCase(),
              style: AppType.body(11,
                  w: FontWeight.w800,
                  c: rest ? AppColors.textLow : AppColors.ink(accent)),
            ),
          ),
          Gap.w12,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      rest ? 'Rest day' : routines.map((r) => r.name).join(' + '),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (isToday) ...[
                      Gap.w8,
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text('TODAY',
                            style: AppType.body(9,
                                w: FontWeight.w800, c: AppColors.ink(accent))),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  rest
                      ? 'Nothing scheduled — tap to add one'
                      : '${routines.fold(0, (s, r) => s + r.totalSets)} sets · ~$minutes min',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Icon(Icons.edit_rounded, size: 16, color: AppColors.textLow),
        ],
      ),
    );
  }
}

class _AssignSheet extends StatefulWidget {
  const _AssignSheet({
    required this.weekday,
    required this.routines,
    required this.onToggle,
    required this.onCreate,
  });

  final int weekday;
  final List<Routine> routines;
  final void Function(Routine routine, bool on) onToggle;
  final VoidCallback onCreate;

  @override
  State<_AssignSheet> createState() => _AssignSheetState();
}

class _AssignSheetState extends State<_AssignSheet> {
  late final Set<String> _selected = {
    for (final r in widget.routines)
      if (r.weekdays.contains(widget.weekday)) r.id,
  };

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(Gap.xl),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(Dates.weekdayLabel(widget.weekday),
                style: Theme.of(context).textTheme.headlineMedium),
            Gap.h4,
            Text('Pick what you train on this day. Leave it empty for a rest day.',
                style: Theme.of(context).textTheme.bodySmall),
            Gap.h24,

            if (widget.routines.isEmpty)
              const GdEmptyState(
                icon: Icons.list_alt_rounded,
                title: 'No routines yet',
                message: 'Build one first, then you can drop it onto any day.',
              )
            else
              for (final r in widget.routines) ...[
                _RoutineRow(
                  routine: r,
                  selected: _selected.contains(r.id),
                  onChanged: (on) {
                    setState(() => on ? _selected.add(r.id) : _selected.remove(r.id));
                    widget.onToggle(r, on);
                  },
                ),
                Gap.h8,
              ],

            Gap.h16,
            GdButton(
              label: 'Build a routine for this day',
              icon: Icons.add_rounded,
              style: GdButtonStyle.secondary,
              expanded: true,
              onPressed: widget.onCreate,
            ),
            Gap.h8,
            GdButton(
              label: 'Done',
              icon: Icons.check_rounded,
              expanded: true,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoutineRow extends StatelessWidget {
  const _RoutineRow({
    required this.routine,
    required this.selected,
    required this.onChanged,
  });

  final Routine routine;
  final bool selected;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return GdCard(
      accent: selected ? AppColors.volt : null,
      onTap: () => onChanged(!selected),
      padding: const EdgeInsets.all(Gap.md),
      child: Row(
        children: [
          Icon(
            selected ? Icons.check_circle_rounded : Icons.circle_outlined,
            size: 20,
            color: selected ? AppColors.voltInk : AppColors.textLow,
          ),
          Gap.w12,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(routine.name, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(
                  '${routine.exercises.length} exercises · ${routine.totalSets} sets '
                  '· ~${routine.estimatedMinutes} min',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          if (routine.weekdays.isNotEmpty)
            Text(
              routine.weekdays.map(Dates.weekdayShort).join(' '),
              style: AppType.overline(),
            ),
        ],
      ),
    );
  }
}
