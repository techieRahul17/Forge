import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../arena/providers/arena_provider.dart';
import '../../rewards/presentation/reward_celebration.dart';
import '../../rewards/providers/rewards_provider.dart';
import '../../workout/providers/workout_provider.dart';

/// Bottom-nav container.
///
/// Also the app's single "background loop" host: it keeps arena scores in step
/// with the training log, runs the reward engine, hosts the resume-workout bar
/// so an in-progress session survives navigation, and drains the celebration
/// queue. Putting these here means every tab gets them and no tab has to care.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  static const _tabs = [
    (icon: Icons.bolt_rounded, label: 'Today', color: AppColors.volt),
    (icon: Icons.fitness_center_rounded, label: 'Train', color: AppColors.volt),
    (icon: Icons.restaurant_rounded, label: 'Diet', color: AppColors.ember),
    (icon: Icons.emoji_events_rounded, label: 'Arena', color: AppColors.plasma),
    (icon: Icons.show_chart_rounded, label: 'Progress', color: AppColors.aqua),
  ];

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  bool _showing = false;

  /// Shows queued celebrations one at a time. Two badges unlocking in the same
  /// session should feel like two moments, not one stacked dialog.
  Future<void> _drain() async {
    if (_showing) return;
    _showing = true;
    try {
      while (mounted) {
        final queue = ref.read(pendingRewardsProvider);
        if (queue.isEmpty) break;
        ref.read(pendingRewardsProvider.notifier).state = queue.sublist(1);
        await showRewardCelebration(context, queue.first);
      }
    } finally {
      _showing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(arenaSyncProvider);
    ref.watch(rewardsSyncProvider);

    ref.listen(pendingRewardsProvider, (_, next) {
      if (next.isNotEmpty) WidgetsBinding.instance.addPostFrameCallback((_) => _drain());
    });

    final active = ref.watch(activeWorkoutProvider);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: widget.shell,
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (active != null) _ResumeBar(title: active.title),
          Container(
            decoration: BoxDecoration(
              color: scheme.surface,
              border: Border(top: BorderSide(color: scheme.outline)),
            ),
            child: SafeArea(
              top: false,
              child: SizedBox(
                height: 62,
                child: Row(
                  children: [
                    for (var i = 0; i < AppShell._tabs.length; i++)
                      Expanded(
                        child: _NavItem(
                          data: AppShell._tabs[i],
                          selected: widget.shell.currentIndex == i,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            widget.shell.goBranch(
                              i,
                              initialLocation: i == widget.shell.currentIndex,
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.data, required this.selected, required this.onTap});

  final ({IconData icon, String label, Color color}) data;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tint = AppColors.ink(data.color);
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.xs + 2),
            decoration: BoxDecoration(
              color: selected
                  ? data.color.withValues(alpha: AppColors.isDark ? 0.16 : 0.14)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(99),
            ),
            child: Icon(
              data.icon,
              size: 21,
              color: selected ? tint : AppColors.textLow,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            data.label,
            style: AppType.body(10.5,
                w: FontWeight.w700, c: selected ? tint : AppColors.textLow),
          ),
        ],
      ),
    );
  }
}

/// Persistent "you left a workout running" strip.
class _ResumeBar extends StatelessWidget {
  const _ResumeBar({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => context.push(Routes.activeWorkout),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.md),
          decoration: const BoxDecoration(gradient: AppColors.gVolt),
          child: Row(
            children: [
              const Icon(Icons.play_circle_fill_rounded, color: Color(0xFF0A1400), size: 20),
              Gap.w12,
              Expanded(
                child: Text(
                  '$title in progress',
                  style: AppType.body(13.5, w: FontWeight.w800, c: const Color(0xFF0A1400)),
                ),
              ),
              Text('RESUME', style: AppType.overline(c: const Color(0xFF0A1400))),
              Gap.w4,
              const Icon(Icons.chevron_right_rounded, color: Color(0xFF0A1400), size: 18),
            ],
          ),
        ),
      ),
    );
  }
}
