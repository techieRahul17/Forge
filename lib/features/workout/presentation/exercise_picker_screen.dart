import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../core/widgets/gd_card.dart';
import '../../../core/widgets/gd_stats.dart';
import '../../../data/models/exercise.dart';
import '../../profile/providers/profile_provider.dart';
import '../providers/workout_provider.dart';
import 'exercise_detail_screen.dart';
import 'gear_picker.dart';

/// The exercise library.
///
/// Two modes share one screen:
///  * **pick** (default, used by the routine editor and the live workout):
///    tapping a row pops its id back to the caller; the info button opens the
///    guide, which can also add it.
///  * **browse** ([ExerciseLibraryScreen]): tapping opens the guide.
/// Which exercises to list: all of them, the ones your gear allows, or the ones
/// that need nothing.
enum _Scope { all, myGear, home }

class ExercisePickerScreen extends ConsumerStatefulWidget {
  const ExercisePickerScreen({super.key, this.browse = false, this.homeOnly = false});

  final bool browse;

  /// Opened from "Home workouts": start on what you can do at home, with your
  /// own gear if you have set it.
  final bool homeOnly;

  @override
  ConsumerState<ExercisePickerScreen> createState() => _ExercisePickerScreenState();
}

/// Browse-only entry point for the library.
class ExerciseLibraryScreen extends StatelessWidget {
  const ExerciseLibraryScreen({super.key, this.homeOnly = false});

  final bool homeOnly;

  @override
  Widget build(BuildContext context) => ExercisePickerScreen(browse: true, homeOnly: homeOnly);
}

class _ExercisePickerScreenState extends ConsumerState<ExercisePickerScreen> {
  String _query = '';
  MuscleGroup? _group;
  late _Scope _scope = _initialScope();
  final _search = TextEditingController();

  _Scope _initialScope() {
    final gear = ref.read(gearProvider);
    if (gear.hasGym) return widget.homeOnly ? _Scope.home : _Scope.all;
    return _Scope.myGear;
  }

  Future<void> _editGear() async {
    final gear = await showGearSheet(context);
    if (!mounted || gear == null) return;
    setState(() => _scope = gear.hasGym ? _Scope.all : _Scope.myGear);
  }

  void _toggle(_Scope s) => setState(() => _scope = _scope == s ? _Scope.all : s);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _openGuide(Exercise e) async {
    final picked = await openExerciseGuide(context, e.id, selectable: !widget.browse);
    if (!mounted || picked == null) return;
    context.pop(picked);
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(exerciseSearchProvider((query: _query, group: _group)));
    final gear = ref.watch(gearProvider);
    final home = _scope == _Scope.home;
    final results = switch (_scope) {
      _Scope.all => all,
      _Scope.myGear => all.where((e) => e.canDoWith(gear)).toList(),
      _Scope.home => all.where((e) => e.home).toList(),
    };
    final limited = _scope != _Scope.all;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          !widget.browse
              ? 'Add exercise'
              : home || (widget.homeOnly && limited)
              ? 'Home workouts'
              : 'Exercise library',
        ),
        actions: [
          GdIconButton(
            icon: Icons.tune_rounded,
            tooltip: 'What equipment do you have?',
            onPressed: _editGear,
          ),
          Gap.w16,
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.md),
            child: TextField(
              controller: _search,
              autofocus: !widget.browse,
              onChanged: (v) => setState(() => _query = v),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: home ? 'Search squats, push-ups, planks…' : 'Search bench, squat, rows…',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => setState(() {
                          _search.clear();
                          _query = '';
                        }),
                      ),
              ),
            ),
          ),
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
              children: [
                // With no gear at all the two filters are the same list.
                if (!gear.hasGym && gear.isNotEmpty)
                  _FilterChip(
                    label: 'My gear',
                    icon: Icons.fitness_center_rounded,
                    selected: _scope == _Scope.myGear,
                    onTap: () => _toggle(_Scope.myGear),
                  ),
                _FilterChip(
                  label: 'No equipment',
                  icon: Icons.home_rounded,
                  selected: home || (gear.isEmpty && limited),
                  onTap: () => _toggle(gear.isEmpty ? _Scope.myGear : _Scope.home),
                ),
                Container(
                  width: 1,
                  margin: const EdgeInsets.only(right: Gap.sm, top: 8, bottom: 8),
                  color: AppColors.stroke,
                ),
                _FilterChip(
                  label: 'All',
                  selected: _group == null,
                  onTap: () => setState(() => _group = null),
                ),
                for (final g in MuscleGroup.values)
                  _FilterChip(
                    label: g.label,
                    color: groupColor(g),
                    selected: _group == g,
                    onTap: () => setState(() => _group = _group == g ? null : g),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.md, Gap.lg, Gap.sm),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${results.length} EXERCISES'
                    '${_scope == _Scope.myGear && gear.isNotEmpty ? ' · ${gear.summary.toUpperCase()}' : ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.overline(),
                  ),
                ),
                Gap.w8,
                if (!widget.browse) ...[
                  Icon(Icons.play_circle_outline_rounded, size: 14, color: AppColors.textLow),
                  Gap.w4,
                  Text('Tap ⓘ for demo & muscles', style: AppType.body(11.5, c: AppColors.textLow)),
                ],
              ],
            ),
          ),
          Expanded(
            child: results.isEmpty
                ? const GdEmptyState(
                    icon: Icons.search_off_rounded,
                    title: 'Nothing found',
                    message: 'Try a different name or clear the filters.',
                  )
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.xl),
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 440,
                      mainAxisExtent: 82,
                      crossAxisSpacing: Gap.sm,
                      mainAxisSpacing: Gap.sm,
                    ),
                    itemCount: results.length,
                    itemBuilder: (context, i) {
                      final e = results[i];
                      return _ExerciseRow(
                        exercise: e,
                        browse: widget.browse,
                        onTap: () => widget.browse ? _openGuide(e) : context.pop(e.id),
                        onInfo: () => _openGuide(e),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _ExerciseRow extends StatelessWidget {
  const _ExerciseRow({
    required this.exercise,
    required this.browse,
    required this.onTap,
    required this.onInfo,
  });

  final Exercise exercise;
  final bool browse;
  final VoidCallback onTap;
  final VoidCallback onInfo;

  @override
  Widget build(BuildContext context) {
    final e = exercise;
    return GdCard(
      padding: const EdgeInsets.fromLTRB(Gap.sm, Gap.sm, Gap.xs, Gap.sm),
      onTap: onTap,
      child: Row(
        children: [
          ExerciseThumb(exercise: e, size: 62),
          Gap.w12,
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  e.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  targetSummary(e),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.body(
                    12,
                    w: FontWeight.w600,
                    c: AppColors.ink(groupColor(e.group)),
                  ),
                ),
                const SizedBox(height: 2),
                Text(e.equipmentLabel.toUpperCase(), maxLines: 1, style: AppType.overline()),
              ],
            ),
          ),
          if (!browse)
            GdIconButton(
              icon: Icons.info_outline_rounded,
              tooltip: 'Demo & muscles',
              onPressed: onInfo,
              size: 38,
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.sm),
            child: Icon(
              browse ? Icons.chevron_right_rounded : Icons.add_circle_rounded,
              color: browse ? AppColors.textLow : AppColors.voltInk,
              size: browse ? 22 : 26,
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.color,
    this.icon,
  });

  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.ink(color ?? AppColors.volt);
    return Padding(
      padding: const EdgeInsets.only(right: Gap.sm),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(99),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: Gap.sm),
            decoration: BoxDecoration(
              color: selected ? c.withValues(alpha: 0.16) : AppColors.surface,
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: selected ? c : AppColors.stroke),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 15, color: selected ? c : AppColors.textMid),
                  const SizedBox(width: 5),
                ],
                Text(
                  label,
                  style: AppType.body(
                    12.5,
                    w: selected ? FontWeight.w800 : FontWeight.w600,
                    c: selected ? c : AppColors.textMid,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
