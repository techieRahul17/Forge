import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../core/widgets/gd_card.dart';
import '../../../core/widgets/gd_stats.dart';
import '../../../data/models/exercise.dart';
import '../../../data/models/exercise_guide.dart';
import '../../../data/models/home_workout.dart';
import '../../../data/seed/exercise_seed.dart';
import '../../../data/seed/home_workout_seed.dart';
import '../../profile/providers/profile_provider.dart';
import '../providers/plan_provider.dart';
import '../providers/skill_provider.dart';
import 'exercise_detail_screen.dart';
import 'gear_picker.dart';
import 'plan_card.dart';

/// Ready-made sessions and plans that need no gym.
class HomeWorkoutsScreen extends ConsumerStatefulWidget {
  const HomeWorkoutsScreen({super.key});

  @override
  ConsumerState<HomeWorkoutsScreen> createState() => _HomeWorkoutsScreenState();
}

class _HomeWorkoutsScreenState extends ConsumerState<HomeWorkoutsScreen> {
  /// Upper bound in minutes, or null for any length.
  int? _minutes;
  WorkoutFocus? _focus;
  bool _quiet = false;

  /// Null until the person says otherwise: gym members start by seeing
  /// everything, everyone else sees what they have the gear for.
  bool? _mine;

  @override
  Widget build(BuildContext context) {
    final gear = ref.watch(gearProvider);
    final active = ref.watch(planStatusProvider);
    final mine = _mine ?? !gear.hasGym;
    // Owning a gym card says nothing about what is in the living room.
    final home = gear.hasGym ? const <Gear>{} : gear;

    final workouts = [
      for (final w in HomeWorkoutSeed.all)
        if ((!mine || w.canDoWith(home)) &&
            (!_quiet || w.quiet) &&
            (_focus == null || w.focus == _focus) &&
            (_minutes == null || w.minutes <= _minutes!))
          w,
    ];
    final plans = [
      for (final p in HomeWorkoutSeed.plans)
        if ((!mine || p.canDoWith(home)) && (!_quiet || p.quiet)) p,
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Home workouts'),
        actions: [
          IconButton(
            tooltip: 'Moves you can do at home',
            icon: const Icon(Icons.menu_book_rounded),
            onPressed: () => context.push(Routes.homeLibrary),
          ),
          Gap.w8,
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.huge),
        children: [
          if (active != null) ...[PlanCard(status: active), Gap.h12],
          _BuildCard(lead: active == null),
          Gap.h12,
          const _SkillsCard(),
          Gap.h32,
          const GdSectionHeader(
            title: 'Plans',
            subtitle: 'Several weeks, a little harder each time',
          ),
          if (plans.isEmpty)
            Text('No plan fits these filters.', style: AppType.body(14, c: AppColors.textMid))
          else
            SizedBox(
              height: 168,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                itemCount: plans.length,
                separatorBuilder: (_, _) => Gap.w12,
                itemBuilder: (_, i) => _PlanTile(plan: plans[i]),
              ),
            ),
          Gap.h32,
          GdSectionHeader(
            title: 'Single workouts',
            subtitle: workouts.length == 1 ? '1 workout' : '${workouts.length} workouts',
          ),
          _filters(gear, mine),
          Gap.h16,
          if (workouts.isEmpty)
            GdEmptyState(
              icon: Icons.search_off_rounded,
              title: 'Nothing fits all of that',
              message: 'Take one of the filters off and there will be something here.',
              action: GdButton(
                label: 'Clear filters',
                onPressed: () => setState(() {
                  _minutes = null;
                  _focus = null;
                  _quiet = false;
                  _mine = false;
                }),
              ),
            )
          else
            ResponsiveGrid(
              minTileWidth: 320,
              maxColumns: 2,
              children: [for (final w in workouts) _WorkoutTile(workout: w)],
            ),
        ],
      ),
    );
  }

  Widget _filters(Set<Gear> gear, bool mine) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Wrap(
        spacing: Gap.sm,
        runSpacing: Gap.sm,
        children: [
          for (final m in const [10, 20, 30])
            GdPill(
              label: 'Under $m min',
              selected: _minutes == m,
              onTap: () => setState(() => _minutes = _minutes == m ? null : m),
            ),
          GdPill(
            label: 'No jumping',
            icon: Icons.volume_off_rounded,
            selected: _quiet,
            onTap: () => setState(() => _quiet = !_quiet),
          ),
          GdPill(
            label: gear.hasGym || gear.isEmpty ? 'No equipment' : 'My gear',
            icon: Icons.check_circle_rounded,
            selected: mine,
            onTap: () => setState(() => _mine = !mine),
          ),
          if (!gear.hasGym)
            GdPill(
              label: 'Change gear',
              icon: Icons.tune_rounded,
              selected: false,
              onTap: () => showGearSheet(context),
            ),
        ],
      ),
      Gap.h8,
      Wrap(
        spacing: Gap.sm,
        runSpacing: Gap.sm,
        children: [
          for (final f in WorkoutFocus.values)
            GdPill(
              label: f.label,
              accent: AppColors.pink,
              selected: _focus == f,
              onTap: () => setState(() => _focus = _focus == f ? null : f),
            ),
        ],
      ),
    ],
  );
}

/// The way into the skill ladders, with where you stand on each.
class _SkillsCard extends ConsumerWidget {
  const _SkillsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ladders = ref.watch(skillProgressProvider);
    return GdCard(
      onTap: () => context.push(Routes.skills),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Skill ladders', style: AppType.display(22))),
              Icon(Icons.arrow_forward_rounded, color: AppColors.textHi),
            ],
          ),
          Gap.h4,
          Text(
            'From knee push-ups to one arm, from squats to pistols. Hit the target and '
            'the next step opens.',
            style: AppType.body(14, h: 1.4, c: AppColors.textMid),
          ),
          Gap.h12,
          Wrap(
            spacing: Gap.sm,
            runSpacing: Gap.sm,
            children: [
              for (final p in ladders)
                GdBadge(
                  '${p.ladder.name} ${p.cleared}/${p.ladder.steps.length}',
                  color: p.cleared > 0 ? AppColors.limeInk : AppColors.textMid,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BuildCard extends StatelessWidget {
  const _BuildCard({required this.lead});

  /// Solid lime, unless a plan above already holds that spot.
  final bool lead;

  @override
  Widget build(BuildContext context) {
    final fg = lead ? AppColors.onAccent : AppColors.textHi;
    return GdCard(
      fill: lead ? AppColors.lime : null,
      onTap: () => context.push(Routes.builder),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Build one for right now', style: AppType.display(22, c: fg)),
                Gap.h4,
                Text(
                  'Say how long you have and how much room. You get a session that fits.',
                  style: AppType.body(14, h: 1.4, c: lead ? fg : AppColors.textMid),
                ),
              ],
            ),
          ),
          Gap.w12,
          Icon(Icons.arrow_forward_rounded, color: fg),
        ],
      ),
    );
  }
}

/// "10 min, beginner, no equipment"
String workoutFacts(HomeWorkout w) => [
  '${w.minutes} min',
  w.level.label.toLowerCase(),
  w.gear.isEmpty ? 'no equipment' : w.gear.summary.toLowerCase(),
].join(', ');

class _WorkoutTile extends StatelessWidget {
  const _WorkoutTile({required this.workout});

  final HomeWorkout workout;

  @override
  Widget build(BuildContext context) {
    final first = ExerciseSeed.byId(workout.moves.first.id)!;
    return GdCard(
      onTap: () => context.push(Routes.homeWorkout(workout.id)),
      padding: const EdgeInsets.all(Gap.md),
      child: Row(
        children: [
          ExerciseThumb(exercise: first, size: 84),
          Gap.w16,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  workout.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Gap.h4,
                Text(
                  workoutFacts(workout),
                  maxLines: 2,
                  style: AppType.body(13.5, h: 1.35, c: AppColors.textMid),
                ),
                if (workout.quiet) ...[
                  Gap.h8,
                  const GdBadge('No jumping', icon: Icons.volume_off_rounded),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PlanTile extends StatelessWidget {
  const _PlanTile({required this.plan});

  final HomePlan plan;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 250,
      child: GdCard(
        onTap: () => context.push(Routes.plan(plan.id)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              plan.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppType.display(22, w: FontWeight.w800, h: 1.05),
            ),
            Gap.h8,
            Expanded(
              child: Text(
                plan.blurb,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: AppType.body(13, h: 1.4, c: AppColors.textMid),
              ),
            ),
            Text(
              '${plan.weeks} weeks, ${plan.perWeek} a week',
              style: AppType.body(13, w: FontWeight.w700, c: AppColors.limeInk),
            ),
          ],
        ),
      ),
    );
  }
}
