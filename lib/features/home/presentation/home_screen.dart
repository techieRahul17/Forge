import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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
import '../../../data/models/avatar.dart';
import '../../../data/models/rewards.dart';
import '../../../data/models/social.dart';
import '../../../data/models/workout.dart';
import '../../../services/avatar/avatar_view.dart';
import '../../arena/providers/arena_provider.dart';
import '../../coach/providers/coach_provider.dart';
import '../../diet/providers/diet_provider.dart';
import '../../profile/providers/profile_provider.dart';
import '../../rewards/providers/rewards_provider.dart';
import '../../social/presentation/story_composer.dart';
import '../../social/presentation/story_viewer.dart';
import '../../social/providers/social_provider.dart';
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
    final nudge = ref.watch(homeNudgeProvider);
    final cheat = ref.watch(todaysCheatProvider);
    final featured = ref.watch(featuredChallengeProvider);
    final unread = ref.watch(unreadCountProvider);

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(sessionsProvider),
        color: AppColors.volt,
        backgroundColor: AppColors.surfaceHi,
        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              pinned: true,
              backgroundColor: AppColors.void0.withValues(alpha: 0.9),
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_greeting(), style: AppType.overline()),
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
                  if (spec != null)
                    _AvatarHero(spec: spec, dpId: profile.dpId, streak: stats.currentStreak),
                  Gap.h16,

                  if (cheat != null) ...[_CheatBanner(kind: cheat), Gap.h16],

                  _NudgeCard(text: nudge),
                  Gap.h24,

                  if (summary != null) ...[
                    const GdSectionHeader(title: 'Today', subtitle: 'Fuel and effort'),
                    _TodayRings(summary: summary),
                    Gap.h24,
                  ],

                  GdSectionHeader(
                    title: todays.isEmpty ? 'Rest day' : 'On the board',
                    subtitle: Dates.friendly(DateTime.now()),
                    action: 'All routines',
                    onAction: () => context.go(Routes.workout),
                  ),
                  if (todays.isEmpty)
                    _RestDayCard(onBrowse: () => context.go(Routes.workout))
                  else
                    for (final r in todays) ...[_TodayWorkoutCard(routine: r), Gap.h12],
                  Gap.h24,

                  if (featured != null) ...[
                    const GdSectionHeader(title: 'Arena', subtitle: 'Where you stand right now'),
                    _ArenaTeaser(challenge: featured),
                    Gap.h24,
                  ],

                  const GdSectionHeader(title: 'Lifetime', subtitle: 'Everything you have moved'),
                  _LifetimeGrid(
                    volume: stats.totalVolumeKg,
                    calories: stats.totalCaloriesBurned,
                    workouts: stats.totalWorkouts,
                    streak: stats.currentStreak,
                  ),
                  Gap.h16,
                  GdButton(
                    label: 'Ask your coach',
                    icon: Icons.auto_awesome_rounded,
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
    if (h < 12) return 'GOOD MORNING';
    if (h < 17) return 'GOOD AFTERNOON';
    return 'GOOD EVENING';
  }
}

// ------------------------------------------------------------------ parts

class _AvatarHero extends StatelessWidget {
  const _AvatarHero({required this.spec, required this.streak, this.dpId = ''});

  final AvatarSpec spec;
  final int streak;
  final String dpId;

  @override
  Widget build(BuildContext context) {
    final next = spec.tier.next;
    return GdCard(
      accent: AppColors.volt,
      padding: const EdgeInsets.all(Gap.lg),
      child: Row(
        children: [
          ForgeAvatar(spec: spec, dpId: dpId, size: 128),
          Gap.w16,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: Gap.sm + 2, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.volt.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    spec.tier.label.toUpperCase(),
                    style: AppType.overline(c: AppColors.voltInk),
                  ),
                ),
                Gap.h8,
                Text(
                  'V-taper ${Fmt.dec1(spec.taper)}',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                Gap.h4,
                Text(
                  streak > 0
                      ? '$streak day streak — the aura grows with it.'
                      : 'Log a session to start your streak.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                Gap.h12,
                if (next != null) ...[
                  Row(
                    children: [
                      Text('NEXT: ${next.label.toUpperCase()}', style: AppType.overline()),
                      const Spacer(),
                      Text(
                        '${(spec.tierProgress * 100).round()}%',
                        style: AppType.body(11.5, w: FontWeight.w700, c: AppColors.voltInk),
                      ),
                    ],
                  ),
                  Gap.h4,
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: spec.tierProgress,
                      minHeight: 6,
                      backgroundColor: AppColors.stroke,
                      color: AppColors.volt,
                    ),
                  ),
                ] else
                  Text(
                    'Max tier. Legend.',
                    style: AppType.body(12, w: FontWeight.w700, c: AppColors.goldInk),
                  ),
              ],
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 400.ms).slideY(begin: 0.08, end: 0);
  }
}

class _NudgeCard extends StatelessWidget {
  const _NudgeCard({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return GdCard(
      gradient: LinearGradient(
        colors: [AppColors.plasma.withValues(alpha: 0.18), AppColors.volt.withValues(alpha: 0.06)],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.auto_awesome_rounded, size: 18, color: AppColors.plasmaInk),
          Gap.w12,
          Expanded(
            child: Text(
              text,
              style: AppType.body(13.5, h: 1.45, c: AppColors.textHi, w: FontWeight.w500),
            ),
          ),
        ],
      ),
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
                size: 116,
                color: AppColors.ember,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(Fmt.int0(summary.kcal), style: AppType.metric(22)),
                    Text('of ${summary.effectiveKcalTarget}', style: AppType.overline()),
                  ],
                ),
              ),
              GdProgressRing(
                progress: summary.proteinProgress,
                size: 116,
                color: AppColors.protein,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('${summary.protein.round()}', style: AppType.metric(22)),
                    Text('of ${summary.proteinTarget} g', style: AppType.overline()),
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
                  color: AppColors.volt,
                ),
              ),
              Expanded(
                child: _MiniStat(
                  label: 'Left',
                  value: Fmt.int0(summary.kcalRemaining),
                  unit: 'kcal',
                  color: summary.kcalRemaining < 0 ? AppColors.rose : AppColors.aqua,
                ),
              ),
              Expanded(
                child: _MiniStat(
                  label: 'Water',
                  value: Fmt.water(summary.waterMl),
                  color: AppColors.aqua,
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
        Text(label.toUpperCase(), style: AppType.overline()),
        Gap.h4,
        Text(
          unit == null ? value : '$value $unit',
          style: AppType.body(14, w: FontWeight.w800, c: color),
        ),
      ],
    );
  }
}

class _TodayWorkoutCard extends ConsumerWidget {
  const _TodayWorkoutCard({required this.routine});

  final Routine routine;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return GdCard(
      accent: AppColors.volt,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(routine.name, style: Theme.of(context).textTheme.headlineSmall)),
              Text('~${routine.estimatedMinutes} min', style: AppType.overline()),
            ],
          ),
          if (routine.note.isNotEmpty) ...[
            Gap.h8,
            Text(routine.note, style: Theme.of(context).textTheme.bodySmall),
          ],
          Gap.h12,
          Wrap(
            spacing: Gap.sm,
            runSpacing: Gap.xs,
            children: [
              _Tag('${routine.exercises.length} exercises'),
              _Tag('${routine.totalSets} sets'),
            ],
          ),
          Gap.h16,
          GdButton(
            label: 'Start workout',
            icon: Icons.play_arrow_rounded,
            expanded: true,
            onPressed: () async {
              await ref.read(activeWorkoutProvider.notifier).start(routine);
              if (context.mounted) context.push(Routes.activeWorkout);
            },
          ),
        ],
      ),
    );
  }
}

class _RestDayCard extends StatelessWidget {
  const _RestDayCard({required this.onBrowse});

  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) {
    return GdCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Nothing scheduled', style: Theme.of(context).textTheme.titleLarge),
          Gap.h4,
          Text(
            'Recovery is part of the program. If you feel good, run any routine anyway.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          Gap.h16,
          GdButton(
            label: 'Browse routines',
            icon: Icons.list_rounded,
            style: GdButtonStyle.secondary,
            expanded: true,
            onPressed: onBrowse,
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
    final rank = challenge.myRank;
    final gap = challenge.gapToLeader;
    return GdCard(
      accent: AppColors.plasma,
      onTap: () => context.push(Routes.arenaDetail(challenge.id)),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(gradient: AppColors.gPlasma, borderRadius: Radii.rMd),
            child: Center(
              child: Text('#$rank', style: AppType.metric(20, c: Colors.white)),
            ),
          ),
          Gap.w16,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(challenge.title, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(
                  gap > 0
                      ? '${Fmt.compact(gap)} ${challenge.metric.unit} behind the leader'
                      : 'You are leading. Hold it.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                Gap.h4,
                Text(
                  Dates.countdown(challenge.timeLeft),
                  style: AppType.overline(c: AppColors.plasmaInk),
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
          accent: AppColors.volt,
          dense: true,
        ),
        GdStatTile(
          label: 'Kcal burned',
          value: Fmt.compact(calories),
          unit: 'kcal',
          icon: Icons.local_fire_department_rounded,
          accent: AppColors.ember,
          dense: true,
        ),
        GdStatTile(
          label: 'Sessions',
          value: '$workouts',
          icon: Icons.event_available_rounded,
          accent: AppColors.aqua,
          dense: true,
        ),
        GdStatTile(
          label: 'Streak',
          value: '$streak',
          unit: 'days',
          icon: Icons.whatshot_rounded,
          accent: AppColors.rose,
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
                    AvatarChip(seed: seed, size: 56),
                    if (isAdd)
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          width: 20,
                          height: 20,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.volt,
                          ),
                          child: const Icon(Icons.add_rounded, size: 14, color: Color(0xFF0A1400)),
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

class _Tag extends StatelessWidget {
  const _Tag(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Gap.sm + 2, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.surfaceHi,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: AppColors.stroke),
      ),
      child: Text(
        text,
        style: AppType.body(11.5, w: FontWeight.w600, c: AppColors.textMid),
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
                color: AppColors.rose,
                borderRadius: BorderRadius.circular(99),
                border: Border.all(color: AppColors.void0, width: 1.5),
              ),
              child: Text(
                '$count',
                style: AppType.body(9.5, w: FontWeight.w800, c: Colors.white),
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
    final accent = day ? AppColors.plasma : AppColors.ember;

    return GdCard(
      accent: accent,
      onTap: () => context.push(Routes.rewards),
      padding: const EdgeInsets.all(Gap.md),
      child: Row(
        children: [
          Icon(
            day ? Icons.celebration_rounded : Icons.local_pizza_rounded,
            color: AppColors.ink(accent),
          ),
          Gap.w12,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${kind.label} active', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(
                  day
                      ? 'Targets are up 40% today. You earned it — protein still counts.'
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

    paint.shader = const SweepGradient(
      colors: [AppColors.volt, AppColors.aqua, AppColors.plasma, AppColors.ember, AppColors.volt],
    ).createShader(inset);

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
