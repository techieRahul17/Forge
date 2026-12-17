import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_x.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../core/widgets/gd_card.dart';
import '../../../core/widgets/gd_stats.dart';
import '../../../data/models/activity.dart';
import '../../../data/models/workout.dart';
import '../../../data/repositories/local_store.dart';
import '../../workout/providers/workout_provider.dart';
import '../providers/activity_provider.dart';
import 'route_map.dart';

/// Pick something and go. Below that: this week, your records, every outing.
class ActivityScreen extends ConsumerStatefulWidget {
  const ActivityScreen({super.key});

  @override
  ConsumerState<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends ConsumerState<ActivityScreen> {
  late ActivityType _type;
  late ActivityGoal _goal;

  @override
  void initState() {
    super.initState();
    final j = ref.read(localStoreProvider).getMap(LocalStore.kActivityPrefs);
    _type = ActivityType.values.asNameMap()[j?['type']] ?? ActivityType.run;
    _goal = ActivityGoal.fromJson(j?['goal'] as Map?);
  }

  static const _onFoot = [
    ActivityGoal.open(),
    ActivityGoal.distance(3000),
    ActivityGoal.distance(5000),
    ActivityGoal.distance(10000),
    ActivityGoal.time(20 * 60),
    ActivityGoal.time(30 * 60),
    ActivityGoal.time(60 * 60),
  ];
  static const _onWheels = [
    ActivityGoal.open(),
    ActivityGoal.distance(10000),
    ActivityGoal.distance(20000),
    ActivityGoal.distance(40000),
    ActivityGoal.time(30 * 60),
    ActivityGoal.time(60 * 60),
    ActivityGoal.time(120 * 60),
  ];

  /// A treadmill reports its distance at the end, so only time can be a goal.
  List<ActivityGoal> get _goals => [
    for (final g in _type.onWheels ? _onWheels : _onFoot)
      if (_type.outdoor || g.kind != GoalKind.distance) g,
  ];

  void _pick(ActivityType t) => setState(() {
    _type = t;
    if (!_goals.contains(_goal)) _goal = const ActivityGoal.open();
  });

  Future<void> _start() async {
    final workout = ref.read(activeWorkoutProvider);
    if (workout != null && workout.totalSets > 0) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('${workout.title} is still running. Finish it first.'),
            action: SnackBarAction(
              label: 'Open',
              onPressed: () => context.push(Routes.activeWorkout),
            ),
          ),
        );
      return;
    }
    // The live screen shows the search for satellites, so don't wait for it.
    final ready = ref.read(activityTrackerProvider.notifier).prepare(_type, _goal);
    context.push(Routes.liveActivity);
    await ready;
  }

  @override
  Widget build(BuildContext context) {
    final live = ref.watch(activityTrackerProvider);
    final all = ref.watch(activitiesProvider);
    final week = ref.watch(activityWeekProvider);
    final records = ref.watch(activityRecordsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Run, ride, walk'),
        actions: [
          IconButton(
            tooltip: 'Watch or heart-rate strap',
            icon: const Icon(Icons.watch_rounded),
            onPressed: () => context.push(Routes.devices),
          ),
          Gap.w8,
        ],
      ),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.huge),
            sliver: SliverList.list(
              children: [
                if (live != null && live.started)
                  _InProgress(live: live)
                else ...[
                  ResponsiveGrid(
                    minTileWidth: 100,
                    maxColumns: 6,
                    spacing: Gap.sm,
                    children: [
                      for (final t in ActivityType.values)
                        _TypeTile(type: t, selected: t == _type, onTap: () => _pick(t)),
                    ],
                  ),
                  Gap.h16,
                  Wrap(
                    spacing: Gap.sm,
                    runSpacing: Gap.sm,
                    children: [
                      for (final g in _goals)
                        GdPill(
                          label: g.label,
                          selected: g == _goal,
                          accent: AppColors.pink,
                          onTap: () => setState(() => _goal = g),
                        ),
                    ],
                  ),
                  Gap.h16,
                  GdButton(
                    label: _goal.isOpen
                        ? 'Start ${_type.noun}'
                        : 'Start ${_goal.label} ${_type.noun}',
                    icon: Icons.play_arrow_rounded,
                    expanded: true,
                    onPressed: _start,
                  ),
                  Gap.h8,
                  Center(
                    child: TextButton.icon(
                      onPressed: () => context.push(Routes.devices),
                      icon: const Icon(Icons.watch_rounded, size: 18),
                      label: const Text('Add heart rate from a watch or strap'),
                    ),
                  ),
                ],
                Gap.h32,
                if (all.isEmpty)
                  const GdEmptyState(
                    icon: Icons.route_rounded,
                    title: 'Your routes will live here',
                    message:
                        'Each outing keeps its map, its time for every kilometre, and any record '
                        'it broke. It counts towards your streak too.',
                  )
                else ...[
                  _Week(week: week),
                  if (records.isNotEmpty) ...[
                    Gap.h32,
                    const GdSectionHeader(title: 'Records'),
                    ResponsiveGrid(
                      minTileWidth: 150,
                      maxColumns: 3,
                      children: [for (final r in records) _RecordTile(record: r)],
                    ),
                  ],
                  Gap.h32,
                  GdSectionHeader(
                    title: 'All outings',
                    subtitle:
                        '${all.length}, ${Fmt.km(all.fold(0.0, (v, s) => v + s.activity!.distanceM))} km in total',
                  ),
                  for (final s in all) ...[ActivityCard(session: s), Gap.h12],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "5:42 /km" on foot, "24.1 km/h" on wheels.
(String, String) rateOf(ActivitySummary a) =>
    a.type.onWheels ? (Fmt.kmh(a.speed), 'km/h') : (Fmt.pace(a.secondsPerKm), '/km');

class _TypeTile extends StatelessWidget {
  const _TypeTile({required this.type, required this.selected, required this.onTap});

  final ActivityType type;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppColors.onAccent : AppColors.textHi;
    return Semantics(
      button: true,
      selected: selected,
      label: type.label,
      excludeSemantics: true,
      child: Material(
        color: selected ? AppColors.lime : AppColors.surface,
        borderRadius: Radii.rMd,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 88,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(activityIcon(type), size: 30, color: fg),
                Gap.h8,
                Text(
                  type.label,
                  maxLines: 1,
                  style: AppType.body(13, w: FontWeight.w600, c: fg),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InProgress extends StatelessWidget {
  const _InProgress({required this.live});

  final LiveActivity live;

  @override
  Widget build(BuildContext context) => GdCard(
    fill: live.phase == ActivityPhase.paused ? AppColors.pink : AppColors.lime,
    onTap: () => context.push(Routes.liveActivity),
    child: Row(
      children: [
        Icon(activityIcon(live.type), size: 34, color: AppColors.onAccent),
        Gap.w16,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                live.phase == ActivityPhase.paused
                    ? '${live.type.label} paused'
                    : '${live.type.label} in progress',
                style: AppType.display(20, c: AppColors.onAccent),
              ),
              Text(
                '${live.gps ? '${Fmt.km(live.distanceM)} km, ' : ''}${Fmt.clock(live.movingSec)}',
                style: AppType.body(14, w: FontWeight.w600, c: AppColors.onAccent),
              ),
            ],
          ),
        ),
        const Icon(Icons.chevron_right_rounded, color: AppColors.onAccent),
      ],
    ),
  );
}

class _Week extends StatelessWidget {
  const _Week({required this.week});

  final ActivityWeek week;

  @override
  Widget build(BuildContext context) {
    final most = week.metres.fold(1.0, (a, b) => a > b ? a : b);
    final today = DateTime.now().weekday;
    final gap = week.total - week.before;
    final compare = week.before < 100
        ? '${week.count == 1 ? '1 outing' : '${week.count} outings'}, ${Dates.duration(Duration(seconds: week.movingSec))}'
        : gap >= 0
        ? '${Fmt.km(gap)} km more than all of last week'
        : '${Fmt.km(-gap)} km behind last week';
    return GdCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('This week', style: AppType.label()),
          Gap.h4,
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(Fmt.km(week.total), style: AppType.metric(40)),
              Gap.w8,
              Text('km', style: AppType.body(15, c: AppColors.textMid)),
            ],
          ),
          Gap.h4,
          Text(compare, style: AppType.body(13.5, c: AppColors.textMid)),
          Gap.h16,
          SizedBox(
            height: 96,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (i, m) in week.metres.indexed) ...[
                  if (i > 0) Gap.w8,
                  Expanded(
                    child: Semantics(
                      label: '${Dates.weekdayLabel(i + 1)}, ${Fmt.km(m)} kilometres',
                      excludeSemantics: true,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Container(
                            height: m == 0 ? 4 : 8 + 60 * m / most,
                            decoration: BoxDecoration(
                              color: m == 0 ? AppColors.stroke : AppColors.lime,
                              borderRadius: BorderRadius.circular(m == 0 ? 2 : 6),
                            ),
                          ),
                          Gap.h8,
                          Text(
                            Dates.weekdayShort(i + 1),
                            style: AppType.body(
                              12,
                              w: FontWeight.w700,
                              c: i + 1 == today ? AppColors.textHi : AppColors.textLow,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RecordTile extends StatelessWidget {
  const _RecordTile({required this.record});

  final ActivityRecord record;

  @override
  Widget build(BuildContext context) => GdCard(
    onTap: () => context.push(Routes.activityDetail(record.session.id)),
    padding: const EdgeInsets.all(Gap.md),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(record.label, style: AppType.body(13, c: AppColors.textMid)),
        Gap.h4,
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(record.value, style: AppType.metric(24, c: AppColors.limeInk)),
        ),
        Gap.h4,
        Text(Dates.friendly(record.session.startedAt), style: AppType.label()),
      ],
    ),
  );
}

/// One outing in a list.
class ActivityCard extends StatelessWidget {
  const ActivityCard({super.key, required this.session});

  final WorkoutSession session;

  @override
  Widget build(BuildContext context) {
    final a = session.activity!;
    final (rate, unit) = rateOf(a);
    final facts = [
      Fmt.clock(a.movingSec),
      if (a.distanceM >= 10) '$rate $unit',
      '${Fmt.int0(session.caloriesBurned)} kcal',
    ];
    return GdCard(
      onTap: () => context.push(Routes.activityDetail(session.id)),
      padding: const EdgeInsets.all(Gap.md),
      child: Row(
        children: [
          RouteThumb(activity: a),
          Gap.w16,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        session.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.body(14, w: FontWeight.w600, c: AppColors.textHi),
                      ),
                    ),
                    Gap.w8,
                    Text(Dates.relative(session.startedAt), style: AppType.label()),
                  ],
                ),
                Gap.h4,
                Text(
                  a.distanceM >= 10 ? '${Fmt.km(a.distanceM)} km' : Fmt.clock(a.movingSec),
                  style: AppType.metric(22),
                ),
                Gap.h4,
                Text(facts.join(', '), style: AppType.body(13, c: AppColors.textMid)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
