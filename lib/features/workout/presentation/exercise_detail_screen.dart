import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_x.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../core/widgets/gd_card.dart';
import '../../../core/widgets/gd_stats.dart';
import '../../../core/widgets/muscle_map.dart';
import '../../../data/models/exercise.dart';
import '../../../data/models/exercise_guide.dart';
import '../../../data/seed/exercise_guide_seed.dart';
import '../../../services/demo/exercise_demo.dart';
import '../providers/workout_provider.dart';

/// Colour that represents a muscle group across the exercise screens.
Color groupColor(MuscleGroup g) => switch (g) {
  MuscleGroup.chest => AppColors.rose,
  MuscleGroup.back => AppColors.aqua,
  MuscleGroup.legs => AppColors.plasma,
  MuscleGroup.shoulders => AppColors.gold,
  MuscleGroup.arms => AppColors.volt,
  MuscleGroup.core => AppColors.ember,
  MuscleGroup.cardio => AppColors.ember,
  MuscleGroup.fullBody => AppColors.volt,
};

/// One-line target summary: "Chest · Front delts · Triceps".
String targetSummary(Exercise e, {int max = 3}) {
  final g = ExerciseGuideSeed.byId(e.id);
  if (g == null) return e.group.label;
  return g.allMuscles.take(max).map((m) => m.label).join(' · ');
}

/// Opens an exercise's guide. With [selectable] the page shows an "Add"
/// button and completes with the exercise id when tapped.
Future<String?> openExerciseGuide(
  BuildContext context,
  String exerciseId, {
  bool selectable = false,
}) => context.push<String>('/exercise/$exerciseId', extra: selectable);

/// Small still-frame demo tile for lists, tinted by muscle group.
class ExerciseThumb extends StatelessWidget {
  const ExerciseThumb({super.key, required this.exercise, this.size = 52, this.playing = false});

  final Exercise exercise;
  final double size;
  final bool playing;

  @override
  Widget build(BuildContext context) {
    final guide = ExerciseGuideSeed.byId(exercise.id);
    final c = groupColor(exercise.group);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: c.withValues(alpha: AppColors.isDark ? 0.10 : 0.09),
        borderRadius: BorderRadius.circular(size * 0.26),
        border: Border.all(color: c.withValues(alpha: 0.22)),
      ),
      child: guide == null
          ? Icon(Icons.fitness_center_rounded, color: AppColors.ink(c), size: size * 0.42)
          : ExerciseDemo(
              demoId: guide.demo,
              primary: guide.primary,
              playing: playing,
              accent: AppColors.ink(c),
            ),
    );
  }
}

class ExerciseDetailScreen extends ConsumerStatefulWidget {
  const ExerciseDetailScreen({super.key, required this.exerciseId, this.selectable = false});

  final String exerciseId;
  final bool selectable;

  @override
  ConsumerState<ExerciseDetailScreen> createState() => _ExerciseDetailScreenState();
}

class _ExerciseDetailScreenState extends ConsumerState<ExerciseDetailScreen> {
  bool _playing = true;
  bool _slow = false;

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(workoutRepositoryProvider);
    final exercise = repo.exercise(widget.exerciseId);
    if (exercise == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const GdEmptyState(
          icon: Icons.help_outline_rounded,
          title: 'Exercise not found',
          message: 'It may have been removed from the library.',
        ),
      );
    }
    final guide = ExerciseGuideSeed.byId(exercise.id);
    final history = ref.watch(exerciseHistoryProvider(exercise.id));
    final accent = groupColor(exercise.group);
    final ink = AppColors.ink(accent);

    final demo = _DemoPanel(
      guide: guide,
      accent: ink,
      playing: _playing,
      slow: _slow,
      onTogglePlay: () => setState(() => _playing = !_playing),
      onToggleSpeed: () => setState(() => _slow = !_slow),
    );

    final muscles = guide == null ? null : _MusclesCard(guide: guide, accent: ink);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            backgroundColor: AppColors.void0.withValues(alpha: 0.92),
            title: Text(exercise.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              Gap.lg,
              Gap.sm,
              Gap.lg,
              widget.selectable ? 120 : Gap.huge,
            ),
            sliver: SliverList.list(
              children: [
                LayoutBuilder(
                  builder: (context, c) {
                    // Side by side once both panels can be at least ~300 wide.
                    if (c.maxWidth >= 640 && muscles != null) {
                      return IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(flex: 6, child: demo),
                            Gap.w12,
                            Expanded(flex: 5, child: muscles),
                          ],
                        ),
                      );
                    }
                    return Column(
                      children: [
                        demo,
                        if (muscles != null) ...[Gap.h12, muscles],
                      ],
                    );
                  },
                ),
                Gap.h16,
                _Facts(exercise: exercise, guide: guide, accent: accent),
                if (guide != null) ...[
                  Gap.h24,
                  const GdSectionHeader(title: 'How to do it'),
                  _Steps(steps: guide.steps, accent: ink),
                ],
                if (exercise.cues.isNotEmpty || (guide?.tips.isNotEmpty ?? false)) ...[
                  Gap.h24,
                  const GdSectionHeader(title: 'Form cues'),
                  _BulletCard(
                    items: [...exercise.cues, ...?guide?.tips],
                    icon: Icons.check_circle_rounded,
                    color: AppColors.voltInk,
                  ),
                ],
                if (guide?.mistakes.isNotEmpty ?? false) ...[
                  Gap.h24,
                  const GdSectionHeader(title: 'Common mistakes'),
                  _BulletCard(
                    items: guide!.mistakes,
                    icon: Icons.cancel_rounded,
                    color: AppColors.roseInk,
                  ),
                ],
                Gap.h24,
                const GdSectionHeader(title: 'Your history'),
                _HistoryCard(history: history, exercise: exercise, accent: accent),
              ].animate(interval: 40.ms).fadeIn(duration: 260.ms).slideY(begin: 0.04, end: 0),
            ),
          ),
        ],
      ),
      bottomNavigationBar: widget.selectable
          ? SafeArea(
              minimum: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.lg),
              child: GdButton(
                label: 'Add ${exercise.name}',
                icon: Icons.add_rounded,
                expanded: true,
                onPressed: () {
                  HapticFeedback.mediumImpact();
                  context.pop(exercise.id);
                },
              ),
            )
          : null,
    );
  }
}

// --------------------------------------------------------------------- demo

class _DemoPanel extends StatelessWidget {
  const _DemoPanel({
    required this.guide,
    required this.accent,
    required this.playing,
    required this.slow,
    required this.onTogglePlay,
    required this.onToggleSpeed,
  });

  final ExerciseGuide? guide;
  final Color accent;
  final bool playing;
  final bool slow;
  final VoidCallback onTogglePlay;
  final VoidCallback onToggleSpeed;

  @override
  Widget build(BuildContext context) {
    final g = guide;
    return GdCard(
      padding: EdgeInsets.zero,
      accent: accent,
      child: ClipRRect(
        borderRadius: Radii.rLg,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(0, -0.2),
              radius: 1.0,
              colors: [
                accent.withValues(alpha: AppColors.isDark ? 0.14 : 0.10),
                Colors.transparent,
              ],
            ),
          ),
          child: Column(
            children: [
              AspectRatio(
                aspectRatio: 4 / 3,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: GestureDetector(
                        onTap: onTogglePlay,
                        child: g == null
                            ? Center(
                                child: Icon(
                                  Icons.fitness_center_rounded,
                                  size: 64,
                                  color: AppColors.textLow,
                                ),
                              )
                            : Semantics(
                                label:
                                    'Animated demonstration. Tap to ${playing ? 'pause' : 'play'}.',
                                child: ExerciseDemo(
                                  demoId: g.demo,
                                  primary: g.primary,
                                  secondary: g.secondary,
                                  playing: playing,
                                  speed: slow ? 0.5 : 1,
                                  accent: accent,
                                ),
                              ),
                      ),
                    ),
                    Positioned(
                      left: Gap.md,
                      top: Gap.md,
                      child: _Tag(
                        icon: playing ? Icons.motion_photos_on_rounded : Icons.pause_rounded,
                        label: playing ? 'DEMO' : 'PAUSED',
                        color: accent,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(Gap.md, Gap.sm, Gap.sm, Gap.sm),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: AppColors.stroke)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.timer_outlined, size: 16, color: AppColors.textLow),
                    Gap.w8,
                    Expanded(
                      child: Text(
                        g?.tempo ?? 'Controlled tempo',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.body(12.5, w: FontWeight.w600, c: AppColors.textMid),
                      ),
                    ),
                    _SpeedButton(slow: slow, onTap: onToggleSpeed),
                    GdIconButton(
                      icon: playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      tooltip: playing ? 'Pause' : 'Play',
                      onPressed: onTogglePlay,
                      size: 36,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SpeedButton extends StatelessWidget {
  const _SpeedButton({required this.slow, required this.onTap});

  final bool slow;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Playback speed',
      child: InkWell(
        borderRadius: BorderRadius.circular(99),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.only(right: Gap.sm),
          padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: 6),
          decoration: BoxDecoration(
            color: slow ? AppColors.voltInk.withValues(alpha: 0.14) : Colors.transparent,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: slow ? AppColors.voltInk : AppColors.stroke),
          ),
          child: Text(
            slow ? '0.5×' : '1×',
            style: AppType.body(
              12,
              w: FontWeight.w800,
              c: slow ? AppColors.voltInk : AppColors.textMid,
            ),
          ),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.icon, required this.label, required this.color});

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Gap.sm, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: AppColors.stroke),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          Gap.w4,
          Text(label, style: AppType.overline(c: color)),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ muscles

class _MusclesCard extends StatelessWidget {
  const _MusclesCard({required this.guide, required this.accent});

  final ExerciseGuide guide;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return GdCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('TARGET MUSCLES', style: AppType.overline()),
          Gap.h12,
          SizedBox(
            height: 210,
            child: MuscleMap(primary: guide.primary, secondary: guide.secondary, accent: accent),
          ),
          Gap.h12,
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final m in guide.primary)
                _MuscleChip(label: m.label, color: accent, primary: true),
              for (final m in guide.secondary)
                _MuscleChip(label: m.label, color: accent, primary: false),
            ],
          ),
          Gap.h8,
          Row(
            children: [
              _LegendDot(color: accent, label: 'Primary'),
              Gap.w16,
              _LegendDot(color: accent.withValues(alpha: 0.42), label: 'Secondary'),
            ],
          ),
        ],
      ),
    );
  }
}

class _MuscleChip extends StatelessWidget {
  const _MuscleChip({required this.label, required this.color, required this.primary});

  final String label;
  final Color color;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: primary ? color.withValues(alpha: 0.16) : Colors.transparent,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: primary ? color.withValues(alpha: 0.6) : AppColors.stroke),
      ),
      child: Text(
        label,
        style: AppType.body(12, w: FontWeight.w700, c: primary ? color : AppColors.textMid),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        Gap.w4,
        Text(label, style: AppType.body(11.5, c: AppColors.textLow)),
      ],
    );
  }
}

// -------------------------------------------------------------------- facts

class _Facts extends StatelessWidget {
  const _Facts({required this.exercise, required this.guide, required this.accent});

  final Exercise exercise;
  final ExerciseGuide? guide;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final g = guide;
    return Wrap(
      spacing: Gap.sm,
      runSpacing: Gap.sm,
      children: [
        _Fact(
          icon: Icons.category_rounded,
          label: exercise.group.label,
          color: AppColors.ink(accent),
        ),
        _Fact(icon: Icons.fitness_center_rounded, label: exercise.equipmentLabel),
        if (g != null) _Fact(icon: Icons.hub_rounded, label: g.mechanic.label),
        if (g != null) _DifficultyFact(difficulty: g.difficulty),
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.label, this.color});

  final IconData icon;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppColors.textMid;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: Gap.sm),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: Radii.rSm,
        border: Border.all(color: AppColors.stroke),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: c),
          Gap.w8,
          Text(
            label,
            style: AppType.body(12.5, w: FontWeight.w700, c: AppColors.textHi),
          ),
        ],
      ),
    );
  }
}

class _DifficultyFact extends StatelessWidget {
  const _DifficultyFact({required this.difficulty});

  final Difficulty difficulty;

  @override
  Widget build(BuildContext context) {
    final c = switch (difficulty) {
      Difficulty.beginner => AppColors.voltInk,
      Difficulty.intermediate => AppColors.goldInk,
      Difficulty.advanced => AppColors.roseInk,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: Gap.sm),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: Radii.rSm,
        border: Border.all(color: AppColors.stroke),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 1; i <= 3; i++)
            Container(
              width: 5,
              height: 6.0 + i * 3,
              margin: const EdgeInsets.only(right: 2),
              decoration: BoxDecoration(
                color: i <= difficulty.level ? c : AppColors.stroke,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          Gap.w8,
          Text(
            difficulty.label,
            style: AppType.body(12.5, w: FontWeight.w700, c: AppColors.textHi),
          ),
        ],
      ),
    );
  }
}

// -------------------------------------------------------------------- steps

class _Steps extends StatelessWidget {
  const _Steps({required this.steps, required this.accent});

  final List<String> steps;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return GdCard(
      child: Column(
        children: [
          for (var i = 0; i < steps.length; i++)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Column(
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                          border: Border.all(color: accent.withValues(alpha: 0.5)),
                        ),
                        child: Text(
                          '${i + 1}',
                          style: AppType.body(12, w: FontWeight.w800, c: accent),
                        ),
                      ),
                      if (i < steps.length - 1)
                        Expanded(
                          child: Container(
                            width: 2,
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            color: AppColors.stroke,
                          ),
                        ),
                    ],
                  ),
                  Gap.w12,
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(top: 3, bottom: i < steps.length - 1 ? Gap.lg : 0),
                      child: Text(steps[i], style: AppType.body(14, h: 1.45, c: AppColors.textHi)),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _BulletCard extends StatelessWidget {
  const _BulletCard({required this.items, required this.icon, required this.color});

  final List<String> items;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return GdCard(
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) Gap.h12,
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(icon, size: 18, color: color),
                ),
                Gap.w12,
                Expanded(
                  child: Text(items[i], style: AppType.body(14, h: 1.4, c: AppColors.textHi)),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ history

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.history, required this.exercise, required this.accent});

  final ExerciseHistory history;
  final Exercise exercise;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    if (history.sessions == 0) {
      return GdCard(
        child: Row(
          children: [
            Icon(Icons.insights_rounded, color: AppColors.textLow),
            Gap.w12,
            Expanded(
              child: Text(
                'No sets logged yet. Your best set and estimated max show up here after your first session.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      );
    }
    final weighted = history.bestWeightKg > 0;
    return Row(
      children: [
        Expanded(
          child: GdStatTile(
            label: 'Sessions',
            value: '${history.sessions}',
            icon: Icons.event_available_rounded,
            accent: AppColors.aqua,
            dense: true,
          ),
        ),
        Gap.w12,
        Expanded(
          child: GdStatTile(
            label: weighted ? 'Best set' : 'Last done',
            value: weighted
                ? '${Fmt.dec1(history.bestWeightKg)}×${history.bestReps}'
                : (history.lastDone == null ? '—' : Dates.relative(history.lastDone!)),
            unit: weighted ? 'kg' : null,
            icon: Icons.emoji_events_rounded,
            accent: AppColors.gold,
            dense: true,
          ),
        ),
        if (weighted) ...[
          Gap.w12,
          Expanded(
            child: GdStatTile(
              label: 'Est. 1RM',
              value: Fmt.dec1(history.best1RM),
              unit: 'kg',
              icon: Icons.trending_up_rounded,
              accent: accent,
              dense: true,
            ),
          ),
        ],
      ],
    );
  }
}
