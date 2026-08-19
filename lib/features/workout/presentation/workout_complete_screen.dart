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
import '../../profile/providers/profile_provider.dart';
import '../../social/providers/social_provider.dart';
import '../providers/workout_provider.dart';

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
    // The offline line lands instantly; a cloud reply replaces it when it arrives.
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
                      AvatarView(spec: spec, size: 160)
                          .animate()
                          .scale(duration: 700.ms, curve: Curves.easeOutBack),
                    Gap.h16,
                    Text('SESSION COMPLETE',
                            style: AppType.overline(c: AppColors.voltInk))
                        .animate(delay: 200.ms)
                        .fadeIn(),
                    Gap.h8,
                    Text(session.title,
                            style: AppType.display(30, w: FontWeight.w800),
                            textAlign: TextAlign.center)
                        .animate(delay: 260.ms)
                        .fadeIn()
                        .slideY(begin: 0.2, end: 0),
                  ],
                ),
              ),
              Gap.h24,

              _CoachCard(line: _coachLine),
              Gap.h24,

              if (prs.isNotEmpty) ...[
                const GdSectionHeader(
                    title: 'Personal records', subtitle: 'New numbers as of today'),
                for (final pr in prs) ...[
                  GdCard(
                    accent: AppColors.gold,
                    child: Row(
                      children: [
                        Icon(Icons.emoji_events_rounded, color: AppColors.goldInk),
                        Gap.w12,
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(pr.exerciseName,
                                  style: Theme.of(context).textTheme.titleMedium),
                              Text(
                                pr.isFirstEver
                                    ? 'First logged 1RM'
                                    : 'Up ${Fmt.dec1(pr.delta)} kg from your best',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        Text('${Fmt.dec1(pr.value)} kg',
                            style: AppType.metric(18, c: AppColors.goldInk)),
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
                      accent: AppColors.volt,
                      dense: true,
                    ),
                  ),
                  Gap.w12,
                  Expanded(
                    child: GdStatTile(
                      label: 'Burned',
                      value: Fmt.int0(session.caloriesBurned),
                      unit: 'kcal',
                      accent: AppColors.ember,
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
                      label: 'Sets · reps',
                      value: '${session.totalSets} · ${session.totalReps}',
                      accent: AppColors.aqua,
                      dense: true,
                    ),
                  ),
                  Gap.w12,
                  Expanded(
                    child: GdStatTile(
                      label: 'Duration',
                      value: '${session.duration.inMinutes}',
                      unit: 'min',
                      accent: AppColors.plasma,
                      dense: true,
                    ),
                  ),
                ],
              ),
              Gap.h16,

              GdCard(
                gradient: LinearGradient(colors: [
                  AppColors.volt.withValues(alpha: 0.14),
                  AppColors.plasma.withValues(alpha: 0.10),
                ]),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('LIFETIME', style: AppType.overline()),
                    Gap.h8,
                    Text(
                      '${Fmt.compact(stats.totalVolumeKg)} kg moved — that is '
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
                        await ref
                            .read(storiesProvider.notifier)
                            .shareWorkout(session, name);
                        if (prs.isNotEmpty) {
                          await ref.read(storiesProvider.notifier).sharePr(
                                prs.first.exerciseName,
                                prs.first.value,
                                name,
                              );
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
            colors: const [
              AppColors.volt,
              AppColors.plasma,
              AppColors.ember,
              AppColors.gold,
            ],
          ),
        ],
      ),
    );
  }
}

class _CoachCard extends StatelessWidget {
  const _CoachCard({required this.line});

  final String? line;

  @override
  Widget build(BuildContext context) {
    return GdCard(
      accent: AppColors.plasma,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: const BoxDecoration(
              gradient: AppColors.gPlasma,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.auto_awesome_rounded, size: 18, color: Colors.white),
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
