import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/brand/forge_logo.dart';
import '../../../core/layout/responsive.dart';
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

  static const List<_Tab> _tabs = [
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
    final wc = context.windowClass;
    final index = widget.shell.currentIndex;

    void go(int i) {
      HapticFeedback.selectionClick();
      widget.shell.goBranch(i, initialLocation: i == index);
    }

    // The tab content gets a readable column on wide windows. Phones are
    // untouched: the frame is a no-op below its max width.
    final content = ResponsiveFrame(
      maxWidth: wc.isExpanded ? 880 : Breakpoints.content,
      child: widget.shell,
    );

    if (wc.hasSideNav) {
      return Scaffold(
        body: Row(
          children: [
            _SideNav(
              expanded: wc.isExpanded,
              index: index,
              onSelect: go,
              activeTitle: active?.title,
            ),
            Expanded(child: content),
          ],
        ),
      );
    }

    return Scaffold(
      body: content,
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (active != null) _ResumeBar(title: active.title),
          _BottomNav(index: index, onSelect: go),
        ],
      ),
    );
  }
}

typedef _Tab = ({IconData icon, String label, Color color});

/// Phone navigation: five evenly spaced destinations with a pill that glides
/// to the selected tab rather than blinking between positions.
class _BottomNav extends StatelessWidget {
  const _BottomNav({required this.index, required this.onSelect});

  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tabs = AppShell._tabs;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outline)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: AppColors.isDark ? 0.35 : 0.05),
            blurRadius: 24,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 66,
          child: LayoutBuilder(
            builder: (context, c) {
              final slot = c.maxWidth / tabs.length;
              final tab = tabs[index];
              return Stack(
                children: [
                  // Gliding top indicator.
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 320),
                    curve: Curves.easeOutCubic,
                    left: slot * index + slot / 2 - 14,
                    top: 0,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 320),
                      width: 28,
                      height: 3,
                      decoration: BoxDecoration(
                        color: AppColors.ink(tab.color),
                        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(3)),
                        boxShadow: [
                          BoxShadow(color: tab.color.withValues(alpha: 0.6), blurRadius: 10),
                        ],
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      for (var i = 0; i < tabs.length; i++)
                        Expanded(
                          child: _NavItem(
                            data: tabs[i],
                            selected: index == i,
                            onTap: () => onSelect(i),
                          ),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.data, required this.selected, required this.onTap});

  final _Tab data;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tint = AppColors.ink(data.color);
    return Semantics(
      selected: selected,
      button: true,
      label: data.label,
      child: InkResponse(
        onTap: onTap,
        radius: 36,
        highlightColor: Colors.transparent,
        splashColor: data.color.withValues(alpha: 0.12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              padding: EdgeInsets.symmetric(
                horizontal: selected ? Gap.lg + 2 : Gap.md,
                vertical: Gap.xs + 2,
              ),
              decoration: BoxDecoration(
                color: selected
                    ? data.color.withValues(alpha: AppColors.isDark ? 0.16 : 0.14)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(99),
              ),
              child: AnimatedScale(
                scale: selected ? 1.08 : 1,
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutBack,
                child: Icon(data.icon, size: 22, color: selected ? tint : AppColors.textLow),
              ),
            ),
            const SizedBox(height: 4),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 200),
              style: AppType.body(
                10.5,
                w: selected ? FontWeight.w800 : FontWeight.w600,
                c: selected ? tint : AppColors.textLow,
              ),
              child: Text(data.label, maxLines: 1, overflow: TextOverflow.fade, softWrap: false),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tablet / desktop navigation. Medium windows get a slim icon rail; expanded
/// windows get a full sidebar with the wordmark, shortcuts to the screens that
/// live off the tab bar on phones (coach, social, profile), and the resume
/// card in place of the bottom strip.
class _SideNav extends StatelessWidget {
  const _SideNav({
    required this.expanded,
    required this.index,
    required this.onSelect,
    required this.activeTitle,
  });

  final bool expanded;
  final int index;
  final ValueChanged<int> onSelect;
  final String? activeTitle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final width = expanded ? 248.0 : 92.0;

    final shortcuts = [
      (icon: Icons.menu_book_rounded, label: 'Library', route: Routes.library),
      (icon: Icons.auto_awesome_rounded, label: 'Coach', route: Routes.coach),
      (icon: Icons.forum_rounded, label: 'Social', route: Routes.social),
      (icon: Icons.workspace_premium_rounded, label: 'Rewards', route: Routes.rewards),
      (icon: Icons.person_rounded, label: 'Profile', route: Routes.profile),
    ];

    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      width: width,
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(right: BorderSide(color: scheme.outline)),
      ),
      child: SafeArea(
        right: false,
        // Scrolls only when the window is too short for every item (small
        // landscape windows, split screen); otherwise the Spacer pins the
        // shortcuts to the bottom.
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: expanded
                      ? CrossAxisAlignment.stretch
                      : CrossAxisAlignment.center,
                  children: [
                    Padding(
                      padding: EdgeInsets.fromLTRB(expanded ? Gap.xl : 0, Gap.xl, 0, Gap.xl),
                      child: expanded
                          ? const Align(
                              alignment: Alignment.centerLeft,
                              child: ForgeWordmark(size: 22),
                            )
                          : const ForgeLogo(size: 40),
                    ),
                    if (expanded)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.sm),
                        child: Text('TRAIN', style: AppType.overline()),
                      ),
                    for (var i = 0; i < AppShell._tabs.length; i++)
                      _SideItem(
                        icon: AppShell._tabs[i].icon,
                        label: AppShell._tabs[i].label,
                        color: AppShell._tabs[i].color,
                        selected: index == i,
                        expanded: expanded,
                        onTap: () => onSelect(i),
                      ),
                    const Spacer(),
                    if (expanded)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.lg, Gap.xl, Gap.sm),
                        child: Text('MORE', style: AppType.overline()),
                      )
                    else
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: Gap.sm),
                        child: SizedBox(width: 32, child: Divider(color: scheme.outline)),
                      ),
                    for (final s in shortcuts)
                      _SideItem(
                        icon: s.icon,
                        label: s.label,
                        color: AppColors.plasma,
                        selected: false,
                        expanded: expanded,
                        onTap: () => context.push(s.route),
                      ),
                    if (activeTitle != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(Gap.md, Gap.md, Gap.md, 0),
                        child: _ResumeTile(title: activeTitle!, expanded: expanded),
                      ),
                    Gap.h16,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SideItem extends StatefulWidget {
  const _SideItem({
    required this.icon,
    required this.label,
    required this.color,
    required this.selected,
    required this.expanded,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final bool selected;
  final bool expanded;
  final VoidCallback onTap;

  @override
  State<_SideItem> createState() => _SideItemState();
}

class _SideItemState extends State<_SideItem> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final tint = AppColors.ink(widget.color);
    final sel = widget.selected;
    final fg = sel ? tint : (_hover ? AppColors.textHi : AppColors.textMid);
    final bg = sel
        ? widget.color.withValues(alpha: AppColors.isDark ? 0.14 : 0.12)
        : _hover
        ? AppColors.textHi.withValues(alpha: 0.05)
        : Colors.transparent;

    final item = AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      height: widget.expanded ? 44 : 56,
      width: widget.expanded ? null : 64,
      padding: EdgeInsets.symmetric(horizontal: widget.expanded ? Gap.md : 0),
      decoration: BoxDecoration(color: bg, borderRadius: Radii.rMd),
      child: widget.expanded
          ? Row(
              children: [
                Icon(widget.icon, size: 20, color: fg),
                Gap.w12,
                Expanded(
                  child: Text(
                    widget.label,
                    style: AppType.body(14, w: sel ? FontWeight.w800 : FontWeight.w600, c: fg),
                  ),
                ),
                if (sel)
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: tint,
                      shape: BoxShape.circle,
                      boxShadow: [BoxShadow(color: widget.color, blurRadius: 8)],
                    ),
                  ),
              ],
            )
          : Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(widget.icon, size: 22, color: fg),
                const SizedBox(height: 3),
                Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.fade,
                  softWrap: false,
                  style: AppType.body(10.5, w: sel ? FontWeight.w800 : FontWeight.w600, c: fg),
                ),
              ],
            ),
    );

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: widget.expanded ? Gap.md : 0, vertical: 2),
      child: _MaybeTooltip(
        message: widget.expanded ? null : widget.label,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hover = true),
          onExit: (_) => setState(() => _hover = false),
          child: Semantics(
            button: true,
            selected: sel,
            label: widget.label,
            excludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                HapticFeedback.selectionClick();
                widget.onTap();
              },
              child: item,
            ),
          ),
        ),
      ),
    );
  }
}

class _MaybeTooltip extends StatelessWidget {
  const _MaybeTooltip({required this.message, required this.child});

  final String? message;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      message == null ? child : Tooltip(message: message, child: child);
}

/// Sidebar version of the resume strip.
class _ResumeTile extends StatelessWidget {
  const _ResumeTile({required this.title, required this.expanded});

  final String title;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF0A1400);
    return Material(
      color: Colors.transparent,
      borderRadius: Radii.rMd,
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: const BoxDecoration(gradient: AppColors.gVolt, borderRadius: Radii.rMd),
        child: InkWell(
          onTap: () => context.push(Routes.activeWorkout),
          child: Padding(
            padding: const EdgeInsets.all(Gap.md),
            child: expanded
                ? Row(
                    children: [
                      const Icon(Icons.play_circle_fill_rounded, color: ink, size: 22),
                      Gap.w8,
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('IN PROGRESS', style: AppType.overline(c: ink)),
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppType.body(13, w: FontWeight.w800, c: ink),
                            ),
                          ],
                        ),
                      ),
                    ],
                  )
                : const Icon(Icons.play_arrow_rounded, color: ink),
          ),
        ),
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
