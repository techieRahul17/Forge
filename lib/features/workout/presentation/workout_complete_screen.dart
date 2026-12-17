import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../core/widgets/gd_card.dart';
import '../../../core/widgets/gd_stats.dart';
import '../../../data/models/workout.dart';
import '../../../services/avatar/avatar_view.dart';
import '../../coach/providers/coach_provider.dart';
import '../../arena/presentation/trophies_earned.dart';
import '../../devices/presentation/heart_widgets.dart';
import '../../profile/providers/profile_provider.dart';
import '../../social/providers/social_provider.dart';
import '../../../data/seed/exercise_seed.dart';
import '../providers/skill_provider.dart';
import '../providers/workout_provider.dart';
import '../../../core/feedback/fx.dart';

/// The payoff screen. Confetti, the coach's line, the numbers, and a one-tap
/// share — this is where the loop closes and the user wants to come back.
class WorkoutCompleteScreen extends ConsumerStatefulWidget {
  const WorkoutCompleteScreen({super.key, required this.session});

  final WorkoutSession session;

  @override
  ConsumerState<WorkoutCompleteScreen> createState() => _WorkoutCompleteScreenState();
}

class _WorkoutCompleteScreenState extends ConsumerState<WorkoutCompleteScreen> {
  late final ConfettiController _confetti;
  String? _coachLine;
  bool _shared = false;

  @override
  void initState() {
    super.initState();
    _confetti = ConfettiController(duration: const Duration(seconds: 3))..play();
    // A record or an unlocked skill gets the big moment; any finish gets a win.
    final big =
        ref.read(sessionPrsProvider(widget.session)).isNotEmpty ||
        ref.read(skillUnlocksProvider(widget.session.id)).isNotEmpty;
    big ? Fx.unlock() : Fx.success();
    // The phone's line shows at once; a cloud reply replaces it when it lands.
    _coachLine = ref.read(coachOneShotProvider).celebrateNow();
    ref.read(coachOneShotProvider).celebrate().then((line) {
      if (mounted) setState(() => _coachLine = line);
    });
  }

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final prs = ref.watch(sessionPrsProvider(session));
    final stats = ref.watch(lifetimeStatsProvider);
    final spec = ref.watch(avatarSpecProvider);
    final name = ref.watch(profileProvider)?.name ?? 'You';

    return Scaffold(
      body: Stack(
        alignment: Alignment.topCenter,
        children: [
          ListView(
            padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.xl),
            children: [
              const SizedBox(height: 60),
              Center(
                child: Column(
                  children: [
                    if (spec != null)
                      AvatarView(
                        spec: spec,
                        size: 160,
                      ).animate().scale(duration: 700.ms, curve: Curves.easeOutBack),
                    Gap.h16,
                    Text(
                      'Session complete',
                      style: AppType.label(c: AppColors.limeInk),
                    ).animate(delay: 200.ms).fadeIn(),
                    Gap.h8,
                    Text(
                      session.title,
                      style: AppType.display(30, w: FontWeight.w800),
                      textAlign: TextAlign.center,
                    ).animate(delay: 260.ms).fadeIn().slideY(begin: 0.2, end: 0),
                  ],
                ),
              ),
              Gap.h24,

              TrophiesEarned(sessionId: session.id),
              Gap.h12,
              for (final u in ref.watch(skillUnlocksProvider(session.id))) ...[
                _SkillUnlocked(unlock: u),
                Gap.h12,
              ],
              _CoachCard(line: _coachLine),
              Gap.h24,

              if (prs.isNotEmpty) ...[
                const GdSectionHeader(
                  title: 'Personal records',
                  subtitle: 'New numbers as of today',
                ),
                for (final pr in prs) ...[
                  GdCard(
                    child: Row(
                      children: [
                        Icon(Icons.emoji_events_rounded, color: AppColors.limeInk),
                        Gap.w12,
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(pr.exerciseName, style: Theme.of(context).textTheme.titleMedium),
                              Text(
                                pr.isFirstEver
                                    ? 'First logged 1RM'
                                    : 'Up ${Fmt.dec1(pr.delta)} kg from your best',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '${Fmt.dec1(pr.value)} kg',
                          style: AppType.metric(18, c: AppColors.limeInk),
                        ),
                      ],
                    ),
                  ),
                  Gap.h12,
                ],
                Gap.h12,
              ],

              const GdSectionHeader(title: 'The numbers'),
              Row(
                children: [
                  Expanded(
                    child: GdStatTile(
                      label: 'Volume',
                      value: Fmt.compact(session.totalVolume),
                      unit: 'kg',
                      accent: AppColors.lime,
                      dense: true,
                    ),
                  ),
                  Gap.w12,
                  Expanded(
                    child: GdStatTile(
                      label: 'Burned',
                      value: Fmt.int0(session.caloriesBurned),
                      unit: 'kcal',
                      accent: AppColors.pink,
                      dense: true,
                    ),
                  ),
                ],
              ),
              Gap.h12,
              Row(
                children: [
                  Expanded(
                    child: GdStatTile(
                      label: 'Sets / reps',
                      value: '${session.totalSets} / ${session.totalReps}',
                      accent: AppColors.lime,
                      dense: true,
                    ),
                  ),
                  Gap.w12,
                  Expanded(
                    child: GdStatTile(
                      label: 'Duration',
                      value: '${session.duration.inMinutes}',
                      unit: 'min',
                      accent: AppColors.pink,
                      dense: true,
                    ),
                  ),
                ],
              ),
              Gap.h12,
              if (session.heart != null) ...[HeartCard(session: session), Gap.h12],

              GdCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Lifetime', style: AppType.label()),
                    Gap.h8,
                    Text(
                      '${Fmt.compact(stats.totalVolumeKg)} kg moved. That is '
                      '${Fmt.dec1(stats.elephantsLifted)} elephants.',
                      style: AppType.body(14.5, h: 1.5, c: AppColors.textHi),
                    ),
                    Gap.h4,
                    Text(
                      '${Fmt.compact(stats.totalCaloriesBurned)} kcal burned across '
                      '${stats.totalWorkouts} sessions. Streak: ${stats.currentStreak} days.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              Gap.h24,

              GdButton(
                label: _shared ? 'Shared to your story' : 'Share to your story',
                icon: _shared ? Icons.check_rounded : Icons.ios_share_rounded,
                expanded: true,
                style: _shared ? GdButtonStyle.secondary : GdButtonStyle.primary,
                onPressed: _shared
                    ? null
                    : () async {
                        await ref.read(storiesProvider.notifier).shareWorkout(session, name);
                        if (prs.isNotEmpty) {
                          await ref
                              .read(storiesProvider.notifier)
                              .sharePr(prs.first.exerciseName, prs.first.value, name);
                        }
                        if (mounted) setState(() => _shared = true);
                      },
              ),
              Gap.h12,
              GdButton(
                label: 'Done',
                style: GdButtonStyle.secondary,
                expanded: true,
                onPressed: () => context.go(Routes.home),
              ),
            ],
          ),
          ConfettiWidget(
            confettiController: _confetti,
            blastDirectionality: BlastDirectionality.explosive,
            numberOfParticles: 22,
            maxBlastForce: 18,
            minBlastForce: 6,
            gravity: 0.25,
            colors: const [AppColors.lime, AppColors.pink, Colors.white],
          ),
        ],
      ),
    );
  }
}

/// A ladder step this session cleared.
class _SkillUnlocked extends StatelessWidget {
  const _SkillUnlocked({required this.unlock});

  final SkillUnlock unlock;

  @override
  Widget build(BuildContext context) {
    final cleared = ExerciseSeed.byId(unlock.cleared.exerciseId)!;
    final next = unlock.next == null ? null : ExerciseSeed.byId(unlock.next!.exerciseId);
    return GdCard(
      fill: AppColors.lime,
      onTap: () => context.push(Routes.skills),
      child: Row(
        children: [
          const Icon(Icons.lock_open_rounded, size: 32, color: AppColors.onAccent),
          Gap.w16,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${cleared.name} cleared', style: AppType.display(20, c: AppColors.onAccent)),
                const SizedBox(height: 2),
                Text(
                  next == null
                      ? 'That was the top of the ${unlock.ladder.name.toLowerCase()} ladder.'
                      : 'Next up: ${next.name}, ${unlock.next!.label}.',
                  style: AppType.body(14, w: FontWeight.w600, c: AppColors.onAccent),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.onAccent),
        ],
      ),
    ).animate(delay: 300.ms).fadeIn().scale(begin: const Offset(0.96, 0.96));
  }
}

class _CoachCard extends StatelessWidget {
  const _CoachCard({required this.line});

  final String? line;

  @override
  Widget build(BuildContext context) {
    return GdCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: const BoxDecoration(color: AppColors.pink, shape: BoxShape.circle),
            child: const Icon(Icons.sports_rounded, size: 18, color: AppColors.onAccent),
          ),
          Gap.w16,
          Expanded(
            child: line == null
                ? const SizedBox(
                    height: 40,
                    child: Center(
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  )
                : Text(
                    line!,
                    style: AppType.body(15, h: 1.5, w: FontWeight.w600, c: AppColors.textHi),
                  ).animate().fadeIn(duration: 400.ms),
          ),
        ],
      ),
    );
  }
}
