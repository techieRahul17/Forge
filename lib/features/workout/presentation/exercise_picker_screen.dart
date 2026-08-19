import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/gd_card.dart';
import '../../../core/widgets/gd_stats.dart';
import '../../../data/models/exercise.dart';
import '../providers/workout_provider.dart';

/// Exercise library browser. Pops the chosen exercise id back to the caller,
/// so both the routine editor and the live workout can reuse it.
class ExercisePickerScreen extends ConsumerStatefulWidget {
  const ExercisePickerScreen({super.key});

  @override
  ConsumerState<ExercisePickerScreen> createState() => _ExercisePickerScreenState();
}

class _ExercisePickerScreenState extends ConsumerState<ExercisePickerScreen> {
  String _query = '';
  MuscleGroup? _group;

  @override
  Widget build(BuildContext context) {
    final results =
        ref.watch(exerciseSearchProvider((query: _query, group: _group)));

    return Scaffold(
      appBar: AppBar(title: const Text('Add exercise')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.md),
            child: TextField(
              autofocus: true,
              onChanged: (v) => setState(() => _query = v),
              decoration: const InputDecoration(
                hintText: 'Search bench, squat, rows…',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
          ),
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
              children: [
                _FilterChip(
                  label: 'All',
                  selected: _group == null,
                  onTap: () => setState(() => _group = null),
                ),
                for (final g in MuscleGroup.values)
                  _FilterChip(
                    label: g.label,
                    selected: _group == g,
                    onTap: () => setState(() => _group = g),
                  ),
              ],
            ),
          ),
          Gap.h12,
          Expanded(
            child: results.isEmpty
                ? const GdEmptyState(
                    icon: Icons.search_off_rounded,
                    title: 'Nothing found',
                    message: 'Try a different name or clear the muscle filter.',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.xl),
                    itemCount: results.length,
                    separatorBuilder: (_, _) => Gap.h8,
                    itemBuilder: (context, i) {
                      final e = results[i];
                      return GdCard(
                        padding: const EdgeInsets.all(Gap.md),
                        onTap: () => context.pop(e.id),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: _colorFor(e.group).withValues(alpha: 0.16),
                                borderRadius: Radii.rSm,
                              ),
                              child: Icon(_iconFor(e.group),
                                  size: 20, color: _colorFor(e.group)),
                            ),
                            Gap.w12,
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(e.name,
                                      style: Theme.of(context).textTheme.titleMedium),
                                  Text('${e.group.label} · ${e.equipment.name}',
                                      style: AppType.overline()),
                                ],
                              ),
                            ),
                            const Icon(Icons.add_circle_outline_rounded,
                                color: AppColors.volt),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  static Color _colorFor(MuscleGroup g) => switch (g) {
        MuscleGroup.chest => AppColors.rose,
        MuscleGroup.back => AppColors.aqua,
        MuscleGroup.legs => AppColors.plasma,
        MuscleGroup.shoulders => AppColors.gold,
        MuscleGroup.arms => AppColors.volt,
        MuscleGroup.core => AppColors.ember,
        MuscleGroup.cardio => AppColors.ember,
        MuscleGroup.fullBody => AppColors.volt,
      };

  static IconData _iconFor(MuscleGroup g) => switch (g) {
        MuscleGroup.chest => Icons.airline_seat_flat_rounded,
        MuscleGroup.back => Icons.swap_vert_rounded,
        MuscleGroup.legs => Icons.directions_walk_rounded,
        MuscleGroup.shoulders => Icons.open_in_full_rounded,
        MuscleGroup.arms => Icons.sports_martial_arts_rounded,
        MuscleGroup.core => Icons.grid_view_rounded,
        MuscleGroup.cardio => Icons.directions_run_rounded,
        MuscleGroup.fullBody => Icons.accessibility_new_rounded,
      };
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: Gap.sm),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: Gap.sm),
          decoration: BoxDecoration(
            color: selected ? AppColors.volt.withValues(alpha: 0.16) : AppColors.surface,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: selected ? AppColors.volt : AppColors.stroke),
          ),
          child: Text(
            label,
            style: AppType.body(12.5,
                w: FontWeight.w600, c: selected ? AppColors.volt : AppColors.textMid),
          ),
        ),
      ),
    );
  }
}
