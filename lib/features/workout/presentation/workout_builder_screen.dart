import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../core/widgets/gd_stats.dart';
import '../../../data/models/exercise.dart';
import '../../../data/models/exercise_guide.dart';
import '../../../data/models/home_workout.dart';
import '../../../data/repositories/local_store.dart';
import '../../../services/training/workout_builder.dart';
import '../../profile/providers/profile_provider.dart';
import '../providers/workout_provider.dart';
import 'gear_picker.dart';
import 'home_workout_screen.dart';
import 'start_workout.dart';

/// Say how long you have and where you are; get a session that fits.
///
/// There is no "generate" step. Every choice redraws the session below it, so
/// the answer is always on screen.
class WorkoutBuilderScreen extends ConsumerStatefulWidget {
  const WorkoutBuilderScreen({super.key});

  @override
  ConsumerState<WorkoutBuilderScreen> createState() => _WorkoutBuilderScreenState();
}

class _WorkoutBuilderScreenState extends ConsumerState<WorkoutBuilderScreen> {
  late BuildRequest _request;
  late HomeWorkout _workout;
  int _seed = DateTime.now().millisecondsSinceEpoch % 100000;

  @override
  void initState() {
    super.initState();
    final saved = ref.read(localStoreProvider).getMap(LocalStore.kBuilder);
    _request = saved != null
        ? BuildRequest.fromJson(saved)
        : BuildRequest(
            level: ref.read(lifetimeStatsProvider).totalWorkouts < 10
                ? Difficulty.beginner
                : Difficulty.intermediate,
          );
    _request = _request.copyWith(gear: _homeGear(ref.read(gearProvider)));
    _build();
  }

  /// A gym card says nothing about what is in the living room.
  static Set<Gear> _homeGear(Set<Gear> g) => g.hasGym ? const {} : g;

  void _build() => _workout = WorkoutBuilder.build(
    _request,
    seed: _seed,
    muscles: ref.read(muscleStateProvider),
  );

  void _change(BuildRequest next) {
    setState(() {
      _request = next;
      _build();
    });
    ref.read(localStoreProvider).putMap(LocalStore.kBuilder, next.toJson());
  }

  void _swap(int i) {
    final next = WorkoutBuilder.swap(
      _workout,
      i,
      _request,
      seed: ++_seed,
      muscles: ref.read(muscleStateProvider),
    );
    if (next != null) {
      setState(() => _workout = next);
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('No other move of that kind fits your choices')));
  }

  /// "Your chest and triceps worked recently, so there is less for them."
  String? get _resting {
    final fresh = ref.read(muscleStateProvider).fresh.entries.where((e) => e.value > 0.4).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    if (fresh.isEmpty) return null;
    final names = [for (final e in fresh.take(2)) e.key.label.toLowerCase()];
    return 'Your ${names.join(' and ')} worked hard in the last three days, so this leans on the rest.';
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(gearProvider, (_, g) => _change(_request.copyWith(gear: _homeGear(g))));
    final w = _workout;
    final r = _request;
    final routine = w.toRoutine();
    final resting = _resting;

    return Scaffold(
      appBar: AppBar(title: const Text('Build a workout')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.xl),
        children: [
          const _Question('How long have you got?'),
          Row(
            children: [
              for (final (i, m) in BuildRequest.lengths.indexed) ...[
                if (i > 0) Gap.w8,
                Expanded(
                  child: _TimeTile(
                    minutes: m,
                    selected: r.minutes == m,
                    onTap: () => _change(r.copyWith(minutes: m)),
                  ),
                ),
              ],
            ],
          ),
          Gap.h24,
          const _Question('What do you want to work?'),
          Wrap(
            spacing: Gap.sm,
            runSpacing: Gap.sm,
            children: [
              for (final f in WorkoutFocus.values)
                GdPill(
                  label: f.label,
                  selected: r.focus == f,
                  onTap: () => _change(r.copyWith(focus: f)),
                ),
            ],
          ),
          Gap.h24,
          const _Question('How hard, and where?'),
          Wrap(
            spacing: Gap.sm,
            runSpacing: Gap.sm,
            children: [
              for (final l in Difficulty.values)
                GdPill(
                  label: l.label,
                  selected: r.level == l,
                  onTap: () => _change(r.copyWith(level: l)),
                ),
              GdPill(
                label: 'No jumping',
                icon: Icons.volume_off_rounded,
                accent: AppColors.pink,
                selected: r.quiet,
                onTap: () => _change(r.copyWith(quiet: !r.quiet)),
              ),
              GdPill(
                label: 'Just a mat of space',
                icon: Icons.crop_portrait_rounded,
                accent: AppColors.pink,
                selected: r.smallSpace,
                onTap: () => _change(r.copyWith(smallSpace: !r.smallSpace)),
              ),
              GdPill(
                label: r.gear.isEmpty ? 'No equipment' : r.gear.summary,
                icon: Icons.tune_rounded,
                selected: false,
                onTap: () => showGearSheet(context),
              ),
            ],
          ),
          Gap.h32,
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: GdSectionHeader(
                  title: '${w.rounds} rounds, ${w.minutes} minutes',
                  subtitle:
                      '${w.moves.first.workSec} seconds on, ${w.restSec} off. '
                      '${resting ?? 'Take the first round gently to warm up.'}',
                ),
              ),
              Gap.w12,
              GdButton(
                label: 'Shuffle',
                icon: Icons.shuffle_rounded,
                style: GdButtonStyle.secondary,
                compact: true,
                onPressed: () => setState(() {
                  _seed = math.Random().nextInt(1 << 30);
                  _build();
                }),
              ),
            ],
          ),
          for (final (i, m) in w.moves.indexed)
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: MoveRow(
                key: ValueKey('$i${m.id}'),
                move: m,
                sets: null,
                trailing: IconButton(
                  tooltip: 'Swap this move',
                  icon: Icon(Icons.swap_horiz_rounded, color: AppColors.textMid),
                  onPressed: () => _swap(i),
                ),
              ),
            ),
          Gap.h16,
          GdButton(
            label: 'Save to my routines',
            icon: Icons.add_rounded,
            style: GdButtonStyle.secondary,
            expanded: true,
            onPressed: () => saveHomeWorkout(context, ref, w),
          ),
        ],
      ),
      bottomNavigationBar: WorkoutStartBar(
        onFollow: () => startWorkout(context, ref, routine, follow: true),
        onList: () => startWorkout(context, ref, routine),
      ),
    );
  }
}

class _Question extends StatelessWidget {
  const _Question(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Gap.md),
    child: Text(text, style: Theme.of(context).textTheme.headlineSmall),
  );
}

class _TimeTile extends StatelessWidget {
  const _TimeTile({required this.minutes, required this.selected, required this.onTap});

  final int minutes;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppColors.onAccent : AppColors.textHi;
    return Semantics(
      button: true,
      selected: selected,
      label: '$minutes minutes',
      excludeSemantics: true,
      child: Material(
        color: selected ? AppColors.lime : AppColors.surface,
        borderRadius: Radii.rMd,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 74,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('$minutes', style: AppType.metric(24, c: fg)),
                Text('min', style: AppType.body(12, c: selected ? fg : AppColors.textMid)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
