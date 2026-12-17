import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../body/providers/body_provider.dart';
import '../../../core/layout/responsive.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_x.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../core/widgets/gd_card.dart';
import '../../../core/widgets/gd_stats.dart';
import '../../../data/models/arena_tier.dart';
import '../../../data/models/avatar.dart';
import '../../../data/models/rewards.dart';
import '../../../data/models/social.dart';
import '../../../data/models/workout.dart';
import '../../../data/seed/exercise_guide_seed.dart';
import '../../../data/seed/exercise_seed.dart';
import '../../../services/demo/exercise_demo.dart';
import '../../../services/avatar/avatar_view.dart';
import '../../activity/providers/activity_provider.dart';
import '../../arena/presentation/game_widgets.dart';
import '../../arena/providers/arena_provider.dart';
import '../../coach/providers/coach_provider.dart';
import '../../diet/providers/diet_provider.dart';
import '../../profile/providers/profile_provider.dart';
import '../../rewards/providers/rewards_provider.dart';
import '../../social/presentation/story_composer.dart';
import '../../social/presentation/story_viewer.dart';
import '../../social/providers/social_provider.dart';
import '../../workout/presentation/start_workout.dart';
import '../../workout/presentation/plan_card.dart';
import '../../workout/providers/plan_provider.dart';
import '../../workout/providers/workout_provider.dart';

/// The daily dashboard: who you are, what today asks of you, and how close the
/// arena is. Everything on this screen is one tap from acting on it.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    if (profile == null) return const SizedBox.shrink();

    final spec = ref.watch(avatarSpecProvider);
    final stats = ref.watch(lifetimeStatsProvider);
    final summary = ref.watch(macroSummaryProvider);
    final todays = ref.watch(todaysRoutinesProvider);
    final plan = ref.watch(planStatusProvider);
    final body = ref.watch(liveBodyProvider) ?? profile;
    final nudge = ref.watch(homeNudgeProvider);
    final cheat = ref.watch(todaysCheatProvider);
    final featured = ref.watch(featuredChallengeProvider);
    final unread = ref.watch(unreadCountProvider);

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(sessionsProvider),
        color: AppColors.lime,
        backgroundColor: AppColors.surfaceHi,
        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              pinned: true,
              backgroundColor: AppColors.void0,
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_greeting(), style: AppType.label()),
                  Text(profile.name, style: AppType.display(20, w: FontWeight.w800)),
                ],
              ),
              actions: [
                _BadgedButton(
                  icon: Icons.forum_rounded,
                  count: unread,
                  onPressed: () => context.push(Routes.social),
                ),
                Gap.w8,
                GdIconButton(
                  icon: Icons.person_rounded,
                  onPressed: () => context.push(Routes.profile),
                ),
                Gap.w16,
              ],
            ),

            SliverToBoxAdapter(child: _StoryRail(name: profile.name)),

            SliverPadding(
              padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, 100),
              sliver: SliverList.list(
                children: [
                  if (plan != null) ...[
                    PlanCard(status: plan, lead: todays.isEmpty),
                    if (todays.isNotEmpty) Gap.h12,
                  ],
                  if (todays.isEmpty && plan == null)
                    _RestDayCard(onBuild: () => context.push(Routes.builder))
                  else
                    for (final (i, r) in todays.indexed) ...[
                      if (i > 0) Gap.h12,
                      _TodayWorkoutCard(routine: r, lead: i == 0),
                    ],
                  Gap.h12,
                  const _OutsideCard(),
                  Gap.h12,
                  if (cheat != null) ...[_CheatBanner(kind: cheat), Gap.h12],
                  if (spec != null)
                    _AvatarHero(
                      spec: spec,
                      dpId: profile.dpId,
                      streak: stats.currentStreak,
                      standing: ref.watch(ladderStandingProvider),
                      numbers:
                          '${Fmt.weight(body.weightKg)}, ${body.estimatedBodyFat.round()}% body fat',
                    ),
                  Gap.h24,

                  _NudgeCard(text: nudge),
                  Gap.h24,

                  if (summary != null) ...[
                    GdSectionHeader(
                      title: 'Food today',
                      action: 'Log a meal',
                      onAction: () => context.go(Routes.diet),
                    ),
                    _TodayRings(summary: summary),
                    Gap.h24,
                  ],

                  if (featured != null) ...[
                    const GdSectionHeader(title: 'Arena'),
                    _ArenaTeaser(challenge: featured),
                    Gap.h24,
                  ],

                  const GdSectionHeader(title: 'All time'),
                  _LifetimeGrid(
                    volume: stats.totalVolumeKg,
                    calories: stats.totalCaloriesBurned,
                    workouts: stats.totalWorkouts,
                    streak: stats.currentStreak,
                  ),
                  Gap.h16,
                  GdButton(
                    label: 'Ask your coach',
                    icon: Icons.sports_rounded,
                    style: GdButtonStyle.secondary,
                    expanded: true,
                    onPressed: () => context.push(Routes.coach),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }
}

// ------------------------------------------------------------------ parts

class _AvatarHero extends StatelessWidget {
  const _AvatarHero({
    required this.spec,
    required this.streak,
    required this.numbers,
    required this.standing,
    this.dpId = '',
  });

  final AvatarSpec spec;
  final LadderStanding standing;

  /// Weight and body fat in words.
  final String numbers;
  final int streak;
  final String dpId;

  @override
  Widget build(BuildContext context) {
    final next = standing.next;
    return GdCard(
      onTap: () => context.push(Routes.body),
      padding: const EdgeInsets.all(Gap.lg),
      child: Row(
        children: [
          if (dpId.isEmpty || dpId == bodyDpId)
            AvatarView(spec: spec, size: 190, aspect: 0.5)
          else
            ForgeAvatar(spec: spec, dpId: dpId, size: 116),
          Gap.w16,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Medal.arena(standing.arena, size: 36),
                    Gap.w8,
                    Expanded(
                      child: Text(
                        standing.arena.label,
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                    ),
                  ],
                ),
                Gap.h4,
                Text(
                  streak > 0 ? '$streak day streak' : 'Log a session to start your streak.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                Gap.h12,
                Text(numbers, style: AppType.body(14, w: FontWeight.w600)),
                Gap.h12,
                GameBar(standing.progress, height: 6),
                Gap.h8,
                Text(
                  next == null
                      ? 'Top of the ladder'
                      : '${Fmt.int0(standing.toNext)} trophies to ${next.label}',
                  style: AppType.label(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NudgeCard extends StatelessWidget {
  const _NudgeCard({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.sports_rounded, size: 18, color: AppColors.pinkInk),
        Gap.w12,
        Expanded(
          child: Text(text, style: AppType.body(14.5, h: 1.45, c: AppColors.textHi)),
        ),
      ],
    );
  }
}

class _TodayRings extends StatelessWidget {
  const _TodayRings({required this.summary});

  final MacroSummary summary;

  @override
  Widget build(BuildContext context) {
    return GdCard(
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              GdProgressRing(
                progress: summary.kcalProgress,
                size: 132,
                strokeWidth: 9,
                color: AppColors.pink,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(Fmt.int0(summary.kcal), style: AppType.metric(27)),
                    Text(
                      'of ${Fmt.int0(summary.effectiveKcalTarget)} kcal',
                      style: AppType.label(),
                    ),
                  ],
                ),
              ),
              GdProgressRing(
                progress: summary.proteinProgress,
                size: 132,
                strokeWidth: 9,
                color: AppColors.protein,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('${summary.protein.round()}', style: AppType.metric(27)),
                    Text('of ${summary.proteinTarget} g protein', style: AppType.label()),
                  ],
                ),
              ),
            ],
          ),
          Gap.h16,
          Row(
            children: [
              Expanded(
                child: _MiniStat(
                  label: 'Burned',
                  value: Fmt.int0(summary.burned),
                  unit: 'kcal',
                  color: AppColors.textHi,
                ),
              ),
              Expanded(
                child: _MiniStat(
                  label: 'Left',
                  value: Fmt.int0(summary.kcalRemaining),
                  unit: 'kcal',
                  color: summary.kcalRemaining < 0 ? AppColors.pinkInk : AppColors.textHi,
                ),
              ),
              Expanded(
                child: _MiniStat(
                  label: 'Water',
                  value: Fmt.water(summary.waterMl),
                  color: AppColors.textHi,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value, required this.color, this.unit});

  final String label;
  final String value;
  final String? unit;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label, style: AppType.label()),
        Gap.h4,
        Text(
          unit == null ? value : '$value $unit',
          style: AppType.body(14, w: FontWeight.w800, c: color),
        ),
      ],
    );
  }
}

/// Today's session. The first one is the screen's single solid block: the one
/// thing Today wants you to do.
class _TodayWorkoutCard extends ConsumerWidget {
  const _TodayWorkoutCard({required this.routine, required this.lead});

  final Routine routine;
  final bool lead;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hi = lead ? AppColors.onAccent : AppColors.textHi;
    final mid = lead ? AppColors.onAccent : AppColors.textMid;
    final empty = routine.exercises.isEmpty;
    final first = empty ? null : ExerciseSeed.byId(routine.exercises.first.exerciseId);
    final guide = first == null ? null : ExerciseGuideSeed.byId(first.id);

    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          routine.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppType.display(lead ? 40 : 24, c: hi, h: 0.95),
        ),
        Gap.h8,
        Text(
          empty
              ? 'No exercises yet'
              : '${routine.exercises.length} exercises, ${routine.totalSets} sets, '
                    'about ${routine.estimatedMinutes} min',
          style: AppType.body(14.5, c: mid),
        ),
        if (routine.note.isNotEmpty) ...[
          Gap.h4,
          Text(routine.note, style: AppType.body(13, c: mid, h: 1.4)),
        ],
        if (first != null) ...[
          Gap.h12,
          Text(
            'First up: ${first.name}',
            style: AppType.body(13.5, w: FontWeight.w700, c: hi),
          ),
        ],
      ],
    );

    return GdCard(
      fill: lead ? AppColors.lime : null,
      padding: const EdgeInsets.all(Gap.xl - 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (guide == null)
            words
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: words),
                Gap.w12,
                // The first move, being done, so the card shows the session
                // rather than describing it.
                Container(
                  width: 112,
                  height: 132,
                  decoration: BoxDecoration(color: AppColors.void0, borderRadius: Radii.rMd),
                  child: ExerciseDemo(
                    demoId: guide.demo,
                    primary: guide.primary,
                    secondary: guide.secondary,
                    accent: AppColors.lime,
                  ),
                ),
              ],
            ),
          const SizedBox(height: 20),
          Wrap(
            spacing: Gap.sm,
            runSpacing: Gap.sm,
            children: [
              GdButton(
                label: 'Start',
                icon: Icons.play_arrow_rounded,
                style: lead ? GdButtonStyle.onAccent : GdButtonStyle.primary,
                onPressed: empty ? null : () => startWorkout(context, ref, routine),
              ),
              GdButton(
                label: 'Follow along',
                icon: Icons.slideshow_rounded,
                style: lead ? GdButtonStyle.onAccent : GdButtonStyle.secondary,
                onPressed: empty ? null : () => startWorkout(context, ref, routine, follow: true),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One tap to a run or walk, with the week so far.
class _OutsideCard extends ConsumerWidget {
  const _OutsideCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final week = ref.watch(activityWeekProvider);
    return GdCard(
      onTap: () => context.push(Routes.activity),
      child: Row(
        children: [
          Icon(Icons.directions_run_rounded, size: 30, color: AppColors.limeInk),
          Gap.w16,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Run, ride or walk', style: Theme.of(context).textTheme.titleLarge),
                Text(
                  week.count == 0
                      ? 'Track it live on the map'
                      : '${Fmt.km(week.total)} km this week',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: AppColors.textLow),
        ],
      ),
    );
  }
}

class _RestDayCard extends StatelessWidget {
  const _RestDayCard({required this.onBuild});

  final VoidCallback onBuild;

  @override
  Widget build(BuildContext context) {
    return GdCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Rest day', style: AppType.display(40, h: 0.95, c: AppColors.textHi)),
          Gap.h4,
          Text(
            'Nothing is scheduled. If you feel good, ten minutes at home still counts.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          Gap.h16,
          GdButton(
            label: 'Build a short workout',
            icon: Icons.home_rounded,
            style: GdButtonStyle.secondary,
            expanded: true,
            onPressed: onBuild,
          ),
        ],
      ),
    );
  }
}

class _ArenaTeaser extends StatelessWidget {
  const _ArenaTeaser({required this.challenge});

  final Challenge challenge;

  @override
  Widget build(BuildContext context) {
    return GdCard(
      onTap: () => context.push(Routes.arenaDetail(challenge.id)),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(challenge.title, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 2),
                Text(challenge.standingLine, style: Theme.of(context).textTheme.bodySmall),
                Gap.h4,
                Text(
                  Dates.countdown(challenge.timeLeft),
                  style: AppType.body(13, w: FontWeight.w700, c: AppColors.pinkInk),
                ),
              ],
            ),
          ),
          Gap.w12,
          RankTag(challenge.myRank),
          Gap.w4,
          Icon(Icons.chevron_right_rounded, color: AppColors.textLow),
        ],
      ),
    );
  }
}

class _LifetimeGrid extends StatelessWidget {
  const _LifetimeGrid({
    required this.volume,
    required this.calories,
    required this.workouts,
    required this.streak,
  });

  final double volume;
  final double calories;
  final int workouts;
  final int streak;

  @override
  Widget build(BuildContext context) {
    // Two-by-two on phones, one row of four once there is room.
    return ResponsiveGrid(
      minTileWidth: 150,
      children: [
        GdStatTile(
          label: 'Weight lifted',
          value: Fmt.compact(volume),
          unit: 'kg',
          icon: Icons.fitness_center_rounded,
          accent: AppColors.lime,
          dense: true,
        ),
        GdStatTile(
          label: 'Kcal burned',
          value: Fmt.compact(calories),
          unit: 'kcal',
          icon: Icons.local_fire_department_rounded,
          accent: AppColors.pink,
          dense: true,
        ),
        GdStatTile(
          label: 'Sessions',
          value: '$workouts',
          icon: Icons.event_available_rounded,
          accent: AppColors.lime,
          dense: true,
        ),
        GdStatTile(
          label: 'Streak',
          value: '$streak',
          unit: 'days',
          icon: Icons.whatshot_rounded,
          accent: AppColors.pink,
          dense: true,
        ),
      ],
    );
  }
}

/// Horizontal stories rail — your own card first, then friends'.
class _StoryRail extends ConsumerWidget {
  const _StoryRail({required this.name});

  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bundles = ref.watch(storyBundlesProvider);
    final mine = bundles.where((b) => b.isMine).firstOrNull;
    final others = bundles.where((b) => !b.isMine).toList();

    return SizedBox(
      height: 100,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
        children: [
          // Your own ring doubles as the compose button when nothing of yours
          // is live, and opens your story when something is.
          _StoryBubble(
            label: 'Your story',
            seed: 1,
            isAdd: true,
            unseen: mine != null && !mine.allViewed,
            count: mine?.stories.length ?? 0,
            onTap: mine == null
                ? () => showStoryComposer(context)
                : () => showStoryViewer(context, bundleIndex: bundles.indexOf(mine)),
            onLongPress: () => showStoryComposer(context),
          ),
          for (final b in others)
            _StoryBubble(
              label: b.authorName,
              seed: b.avatarSeed,
              unseen: !b.allViewed,
              count: b.stories.length,
              onTap: () => showStoryViewer(context, bundleIndex: bundles.indexOf(b)),
            ),
        ],
      ),
    );
  }
}

class _StoryBubble extends StatelessWidget {
  const _StoryBubble({
    required this.label,
    required this.seed,
    required this.onTap,
    this.onLongPress,
    this.unseen = false,
    this.isAdd = false,
    this.count = 0,
  });

  final String label;
  final int seed;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool unseen;
  final bool isAdd;

  /// How many live stories this author has — drawn as ring segments.
  final int count;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        width: 72,
        margin: const EdgeInsets.only(right: Gap.md),
        child: Column(
          children: [
            CustomPaint(
              painter: _StoryRingPainter(
                unseen: unseen || isAdd,
                segments: count,
                idle: AppColors.stroke,
              ),
              child: Padding(
                padding: const EdgeInsets.all(3.5),
                child: Stack(
                  children: [
                    if (isAdd) const MyAvatarChip(size: 56) else AvatarChip(seed: seed, size: 56),
                    if (isAdd)
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          width: 20,
                          height: 20,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.lime,
                          ),
                          child: const Icon(Icons.add_rounded, size: 14, color: AppColors.onAccent),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Gap.h4,
            Text(
              label,
              style: AppType.body(
                10.5,
                w: unseen ? FontWeight.w700 : FontWeight.w500,
                c: unseen ? AppColors.textHi : AppColors.textMid,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _BadgedButton extends StatelessWidget {
  const _BadgedButton({required this.icon, required this.count, required this.onPressed});

  final IconData icon;
  final int count;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        GdIconButton(icon: icon, onPressed: onPressed),
        if (count > 0)
          Positioned(
            right: -2,
            top: -2,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: AppColors.pink,
                borderRadius: BorderRadius.circular(99),
                border: Border.all(color: AppColors.void0, width: 1.5),
              ),
              child: Text(
                '$count',
                style: AppType.body(9.5, w: FontWeight.w800, c: AppColors.onAccent),
              ),
            ),
          ),
      ],
    );
  }
}

/// Shown on the days a cheat token is spent, so the loosened targets never look
/// like a bug.
class _CheatBanner extends StatelessWidget {
  const _CheatBanner({required this.kind});

  final CheatKind kind;

  @override
  Widget build(BuildContext context) {
    final day = kind == CheatKind.day;

    return GdCard(
      onTap: () => context.push(Routes.cheats),
      padding: const EdgeInsets.all(Gap.md),
      child: Row(
        children: [
          Icon(kind.icon, color: AppColors.pinkInk),
          Gap.w12,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${kind.label} active', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(
                  day
                      ? 'Targets are up 40% today. You earned it. Protein still counts.'
                      : 'Extra headroom in today\'s budget. Spend it on something good.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: AppColors.textLow),
        ],
      ),
    );
  }
}

/// The story ring.
///
/// Split into one arc per live story with a gap between them, so a bundle of
/// three reads as three without needing a count badge. Flat grey once every
/// story in the bundle has been seen — the one signal people already know how
/// to read without being taught.
class _StoryRingPainter extends CustomPainter {
  const _StoryRingPainter({required this.unseen, required this.segments, required this.idle});

  final bool unseen;
  final int segments;
  final Color idle;

  static const _tau = 6.283185307179586;

  @override
  void paint(Canvas canvas, Size size) {
    final inset = (Offset.zero & size).deflate(1.4);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;

    if (!unseen) {
      canvas.drawArc(inset, 0, _tau, false, paint..color = idle);
      return;
    }

    paint.color = AppColors.pinkInk;

    final n = segments <= 1 ? 1 : segments;
    // One story draws an unbroken ring; more than one splits it.
    final gap = n == 1 ? 0.0 : 0.14;
    final sweep = (_tau - gap * n) / n;
    for (var i = 0; i < n; i++) {
      canvas.drawArc(inset, -_tau / 4 + i * (sweep + gap), sweep, false, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _StoryRingPainter old) =>
      old.unseen != unseen || old.segments != segments || old.idle != idle;
}
