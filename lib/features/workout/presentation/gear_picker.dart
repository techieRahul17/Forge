import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../core/widgets/gd_card.dart';
import '../../../data/models/exercise.dart';
import '../../../data/models/workout.dart';
import '../../../data/seed/exercise_seed.dart';
import '../../../services/training/routine_adapter.dart';
import '../../profile/providers/profile_provider.dart';
import '../providers/workout_provider.dart';
import 'exercise_detail_screen.dart';

/// "What do you have?" — the choices themselves, shared by onboarding and
/// [showGearSheet]. "Full gym" and "Nothing" are exclusive; the rest combine.
class GearChoices extends StatelessWidget {
  const GearChoices({super.key, required this.gear, required this.onChanged});

  final Set<Gear> gear;
  final ValueChanged<Set<Gear>> onChanged;

  static IconData _icon(Gear g) => switch (g) {
    Gear.gym => Icons.apartment_rounded,
    Gear.dumbbells => Icons.fitness_center_rounded,
    Gear.kettlebell => Icons.sports_mma_rounded,
    Gear.band => Icons.gesture_rounded,
    Gear.pullupBar => Icons.sports_gymnastics_rounded,
    Gear.jumpRope => Icons.cable_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final home = gear.hasGym ? <Gear>{} : gear;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _GearRow(
          icon: _icon(Gear.gym),
          title: 'Full gym',
          subtitle: 'Barbells, machines, cables and everything else',
          selected: gear.hasGym,
          onTap: () => onChanged({Gear.gym}),
        ),
        Gap.h8,
        _GearRow(
          icon: Icons.self_improvement_rounded,
          title: 'Nothing, just me',
          subtitle: 'Bodyweight only, with a chair or table at most',
          selected: gear.isEmpty,
          onTap: () => onChanged({}),
        ),
        Gap.h16,
        Text('OR PICK WHAT YOU HAVE AT HOME', style: AppType.overline()),
        Gap.h8,
        for (final g in Gear.values.where((g) => g != Gear.gym)) ...[
          _GearRow(
            icon: _icon(g),
            title: g.label,
            selected: home.contains(g),
            onTap: () => onChanged(home.contains(g) ? ({...home}..remove(g)) : {...home, g}),
          ),
          Gap.h8,
        ],
      ],
    );
  }
}

class _GearRow extends StatelessWidget {
  const _GearRow({
    required this.icon,
    required this.title,
    required this.selected,
    required this.onTap,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: GdCard(
        onTap: onTap,
        accent: selected ? AppColors.volt : null,
        padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.md),
        child: Row(
          children: [
            Icon(icon, size: 22, color: selected ? AppColors.voltInk : AppColors.textMid),
            Gap.w16,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleMedium),
                  if (subtitle != null)
                    Text(subtitle!, style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
            Gap.w8,
            Icon(
              selected ? Icons.check_circle_rounded : Icons.circle_outlined,
              color: selected ? AppColors.voltInk : AppColors.textLow,
            ),
          ],
        ),
      ),
    );
  }
}

/// Edits the athlete's gear. Resolves to the new set, or null if dismissed.
Future<Set<Gear>?> showGearSheet(BuildContext context) => showModalBottomSheet<Set<Gear>>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  useRootNavigator: true, // over the tab bar, not under it
  builder: (_) => const _GearSheet(),
);

class _GearSheet extends ConsumerStatefulWidget {
  const _GearSheet();

  @override
  ConsumerState<_GearSheet> createState() => _GearSheetState();
}

class _GearSheetState extends ConsumerState<_GearSheet> {
  late Set<Gear> _gear = ref.read(gearProvider);

  @override
  Widget build(BuildContext context) {
    final count = ExerciseSeed.all.where((e) => e.canDoWith(_gear)).length;
    return _SheetFrame(
      title: 'What do you have?',
      subtitle: 'The exercise library and your plans adapt to this.',
      body: GearChoices(gear: _gear, onChanged: (g) => setState(() => _gear = g)),
      actions: [
        GdButton(
          label: 'Show my $count moves',
          icon: Icons.check_rounded,
          expanded: true,
          onPressed: () async {
            final navigator = Navigator.of(context);
            await ref.read(profileProvider.notifier).update((p) => p.copyWith(gear: _gear));
            navigator.pop(_gear);
          },
        ),
      ],
    );
  }
}

/// Title, scrolling body, and actions that stay visible on short screens.
class _SheetFrame extends StatelessWidget {
  const _SheetFrame({
    required this.title,
    required this.subtitle,
    required this.body,
    required this.actions,
  });

  final String title;
  final String subtitle;
  final Widget body;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.xl, Gap.xl, Gap.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(title, style: Theme.of(context).textTheme.headlineSmall),
                  Gap.h4,
                  Text(subtitle, style: Theme.of(context).textTheme.bodyMedium),
                  Gap.h16,
                  body,
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.sm, Gap.xl, Gap.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, a) in actions.indexed) ...[if (i > 0) Gap.h8, a],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Shown on a routine that needs gear the athlete doesn't own. Renders nothing
/// when the routine is fine as it is.
class GearNotice extends ConsumerWidget {
  const GearNotice({super.key, required this.routine, this.padding = EdgeInsets.zero});

  final Routine routine;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final missing = RoutineAdapter.missing(routine.exercises, ref.watch(gearProvider)).length;
    if (missing == 0) return const SizedBox.shrink();
    return Padding(
      padding: padding,
      child: Material(
        color: AppColors.ember.withValues(alpha: 0.12),
        borderRadius: Radii.rSm,
        child: InkWell(
          borderRadius: Radii.rSm,
          onTap: () => _showSwapSheet(context, routine),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: Gap.md),
            child: Row(
              children: [
                Icon(Icons.swap_horiz_rounded, size: 20, color: AppColors.ink(AppColors.ember)),
                Gap.w8,
                Expanded(
                  child: Text(
                    missing == 1
                        ? '1 move needs gear you don\'t have'
                        : '$missing moves need gear you don\'t have',
                    style: AppType.body(12.5, w: FontWeight.w600, c: AppColors.textMid),
                  ),
                ),
                Gap.w8,
                Text(
                  'See swaps',
                  style: AppType.body(12.5, w: FontWeight.w800, c: AppColors.ink(AppColors.ember)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

void _showSwapSheet(BuildContext context, Routine routine) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  useRootNavigator: true, // over the tab bar, not under it
  builder: (_) => _SwapSheet(routine: routine, messenger: ScaffoldMessenger.of(context)),
);

/// Previews the swaps before anything is changed.
class _SwapSheet extends ConsumerWidget {
  const _SwapSheet({required this.routine, required this.messenger});

  final Routine routine;

  /// The page's messenger: the sheet is gone by the time the snackbar shows.
  final ScaffoldMessengerState messenger;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final owned = ref.watch(gearProvider);
    final adapted = RoutineAdapter.adapt(routine.exercises, owned);
    final routines = ref.read(routinesProvider.notifier);

    void confirm(String message, {VoidCallback? undo}) {
      Navigator.of(context).pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(message),
            action: undo == null ? null : SnackBarAction(label: 'Undo', onPressed: undo),
            persist: false,
          ),
        );
    }

    return _SheetFrame(
      title: 'Swaps for ${routine.name}',
      subtitle: 'Matched to your gear: ${owned.summary}. Sets stay, weights and reps adjust.',
      body: Column(
        children: [
          for (final s in adapted.swaps) ...[_SwapRow(swap: s), Gap.h8],
        ],
      ),
      actions: [
        GdButton(
          label: 'Swap in this routine',
          icon: Icons.swap_horiz_rounded,
          expanded: true,
          onPressed: adapted.exercises.isEmpty
              ? null
              : () async {
                  await routines.replace(routine.copyWith(exercises: adapted.exercises));
                  confirm(
                    '${routine.name} now fits your gear',
                    undo: () => routines.replace(routine),
                  );
                },
        ),
        GdButton(
          label: 'Keep it and save a copy',
          icon: Icons.copy_rounded,
          style: GdButtonStyle.secondary,
          expanded: true,
          onPressed: adapted.exercises.isEmpty
              ? null
              : () async {
                  // No weekdays, or both versions would land on the same day.
                  await routines.add(
                    Routine(
                      id: const Uuid().v4(),
                      name: '${routine.name} (Home)',
                      exercises: adapted.exercises,
                      accentIndex: routine.accentIndex,
                      note: routine.note,
                    ),
                  );
                  confirm('Saved ${routine.name} (Home). Set its days in My week.');
                },
        ),
      ],
    );
  }
}

class _SwapRow extends StatelessWidget {
  const _SwapRow({required this.swap});

  final ExerciseSwap swap;

  @override
  Widget build(BuildContext context) {
    final to = swap.to;
    return GdCard(
      padding: const EdgeInsets.all(Gap.sm),
      child: Row(
        children: [
          ExerciseThumb(exercise: to ?? swap.from, size: 52),
          Gap.w12,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  swap.from.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.body(
                    12,
                    c: AppColors.textLow,
                  ).copyWith(decoration: TextDecoration.lineThrough),
                ),
                Text(
                  to?.name ?? 'Left out: nothing you have matches',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (to != null) Text(to.equipmentLabel.toUpperCase(), style: AppType.overline()),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
