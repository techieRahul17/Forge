import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/brand/forge_logo.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../core/widgets/gd_card.dart';
import '../../../core/widgets/gd_stats.dart';
import '../../../data/models/arena_tier.dart';
import '../../rewards/providers/rewards_provider.dart';

/// The trophy ladder.
///
/// Laid out as a climb rather than a table: one card per arena stacked on a
/// rail, everything above you locked and dimmed, everything below you stamped.
/// The point is that the next arena is always visible and always has a number
/// attached to it.
class LadderScreen extends ConsumerWidget {
  const LadderScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final standing = ref.watch(ladderStandingProvider);
    final breakdown = ref.watch(trophyBreakdownProvider);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            backgroundColor: AppColors.void0,
            title: const Text('The Ladder'),
          ),
          SliverToBoxAdapter(child: ArenaBanner(standing: standing)),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.xl, Gap.lg, Gap.xxl),
            sliver: SliverList.list(
              children: [
                const GdSectionHeader(
                  title: 'Where the trophies come from',
                  subtitle: 'Every one is earned from something you logged',
                ),
                GdCard(
                  child: Column(
                    children: [
                      for (final s in breakdown) ...[
                        _SourceRow(source: s),
                        if (s != breakdown.last) const Divider(height: Gap.xl),
                      ],
                      const Divider(height: Gap.xl),
                      Row(
                        children: [
                          Expanded(
                            child: Text('Total', style: AppType.body(14, w: FontWeight.w800)),
                          ),
                          Text(
                            '${standing.trophies}',
                            style: AppType.metric(20, c: AppColors.limeInk),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Gap.h32,
                const GdSectionHeader(
                  title: 'Arenas',
                  subtitle: 'Each promotion pays out cheat days',
                ),
                // Top arena first — you climb *up* the screen.
                for (final arena in ForgeArena.values.reversed)
                  _LadderRow(arena: arena, standing: standing),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The hero banner: emblem, arena name, trophies and the bar to the next gate.
class ArenaBanner extends StatelessWidget {
  const ArenaBanner({super.key, required this.standing, this.compact = false});

  final LadderStanding standing;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final arena = standing.arena;
    final next = standing.next;

    return Container(
      margin: EdgeInsets.fromLTRB(Gap.lg, compact ? 0 : Gap.sm, Gap.lg, 0),
      padding: EdgeInsets.all(compact ? Gap.lg : Gap.xl),
      decoration: BoxDecoration(borderRadius: Radii.rLg, color: AppColors.surface),
      child: Column(
        children: [
          Row(
            children: [
              ArenaBadge(arena: arena, size: compact ? 56 : 76),
              Gap.w16,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Arena ${arena.index + 1} of ${ForgeArena.values.length}',
                      style: AppType.label(c: AppColors.ink(arena.accent)),
                    ),
                    Gap.h4,
                    Text(
                      arena.label,
                      style: AppType.display(compact ? 20 : 25, w: FontWeight.w800),
                    ),
                    if (!compact) ...[
                      Gap.h4,
                      Text(arena.blurb, style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    children: [
                      Icon(Icons.emoji_events_rounded, size: 16, color: AppColors.limeInk),
                      Gap.w4,
                      Text(
                        '${standing.trophies}',
                        style: AppType.metric(compact ? 20 : 24, c: AppColors.limeInk),
                      ),
                    ],
                  ),
                  Text('Trophies', style: AppType.label()),
                ],
              ),
            ],
          ),
          Gap.h16,
          if (next != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LayoutBuilder(
                builder: (context, c) => Stack(
                  children: [
                    Container(height: 8, color: AppColors.stroke),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 500),
                      curve: Curves.easeOutCubic,
                      height: 8,
                      width: c.maxWidth * standing.progress,
                      decoration: BoxDecoration(
                        color: arena.accent,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Gap.h8,
            Row(
              children: [
                Text(
                  '${standing.toNext} to ${next.label}',
                  style: AppType.body(12.5, w: FontWeight.w700, c: AppColors.ink(next.accent)),
                ),
                const Spacer(),
                if (next.cheatDayReward > 0)
                  Row(
                    children: [
                      Icon(Icons.card_giftcard_rounded, size: 13, color: AppColors.pinkInk),
                      Gap.w4,
                      Text(
                        '${next.cheatDayReward} cheat day${next.cheatDayReward > 1 ? 's' : ''}',
                        style: AppType.body(12, w: FontWeight.w700, c: AppColors.pinkInk),
                      ),
                    ],
                  ),
              ],
            ),
          ] else
            Text(
              'Top of the ladder. Nothing above you.',
              style: AppType.body(13, w: FontWeight.w700, c: AppColors.limeInk),
            ),
        ],
      ),
    );
  }
}

class _LadderRow extends StatelessWidget {
  const _LadderRow({required this.arena, required this.standing});

  final ForgeArena arena;
  final LadderStanding standing;

  @override
  Widget build(BuildContext context) {
    final current = arena == standing.arena;
    final cleared = arena.index < standing.arena.index;
    final locked = arena.index > standing.arena.index;
    final everReached = arena.index <= standing.best.index;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The rail: a continuous line with a node per arena.
          SizedBox(
            width: 30,
            child: CustomPaint(
              painter: _RailPainter(
                color: locked ? AppColors.stroke : arena.accent,
                filled: !locked,
                isFirst: arena == ForgeArena.values.last,
                isLast: arena == ForgeArena.values.first,
                pulsing: current,
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: Gap.md),
              child: Opacity(
                opacity: locked ? 0.55 : 1,
                child: GdCard(
                  selected: current,
                  padding: const EdgeInsets.all(Gap.md),
                  child: Row(
                    children: [
                      ArenaBadge(arena: arena, size: 46, dimmed: locked),
                      Gap.w12,
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    arena.label,
                                    style: Theme.of(context).textTheme.titleMedium,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (current) ...[
                                  Gap.w8,
                                  const GdBadge('You', solid: true),
                                ] else if (cleared) ...[
                                  Gap.w8,
                                  Icon(
                                    Icons.check_circle_rounded,
                                    size: 15,
                                    color: AppColors.limeInk,
                                  ),
                                ] else if (everReached) ...[
                                  Gap.w8,
                                  Icon(Icons.history_rounded, size: 14, color: AppColors.textLow),
                                ],
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              locked ? '${arena.gate} trophies to unlock' : arena.blurb,
                              style: Theme.of(context).textTheme.bodySmall,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      Gap.w8,
                      if (locked)
                        Icon(Icons.lock_rounded, size: 16, color: AppColors.textLow)
                      else if (arena.cheatDayReward > 0)
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.card_giftcard_rounded, size: 15, color: AppColors.pinkInk),
                            Text(
                              '${arena.cheatDayReward}d',
                              style: AppType.body(11, w: FontWeight.w800, c: AppColors.pinkInk),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SourceRow extends StatelessWidget {
  const _SourceRow({required this.source});

  final TrophySource source;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(source.icon, size: 16, color: AppColors.textMid),
        Gap.w12,
        Expanded(child: Text(source.label, style: Theme.of(context).textTheme.bodyMedium)),
        Text(
          '+${source.points}',
          style: AppType.body(
            13.5,
            w: FontWeight.w800,
            c: source.points > 0 ? AppColors.limeInk : AppColors.textLow,
          ),
        ),
      ],
    );
  }
}

/// The hex emblem for one arena — the FORGE mark re-tinted in its colours.
class ArenaBadge extends StatelessWidget {
  const ArenaBadge({super.key, required this.arena, this.size = 56, this.dimmed = false});

  final ForgeArena arena;
  final double size;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final colors = dimmed ? [AppColors.textLow, AppColors.stroke] : arena.colors;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          ForgeLogo(size: size, colors: colors, showPlate: true),
          // The arena's own glyph sits over the plate, small, so the mark is
          // still recognisably FORGE at every tier.
          Positioned(
            right: size * 0.04,
            bottom: size * 0.04,
            child: Container(
              padding: EdgeInsets.all(size * 0.06),
              decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.surface),
              child: Icon(arena.icon, size: size * 0.20, color: AppColors.ink(colors.first)),
            ),
          ),
        ],
      ),
    );
  }
}

class _RailPainter extends CustomPainter {
  const _RailPainter({
    required this.color,
    required this.filled,
    required this.isFirst,
    required this.isLast,
    required this.pulsing,
  });

  final Color color;
  final bool filled;
  final bool isFirst;
  final bool isLast;
  final bool pulsing;

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2;
    final nodeY = math.min(size.height / 2, 34.0);

    final line = Paint()
      ..color = color
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;

    if (!isFirst) canvas.drawLine(Offset(x, 0), Offset(x, nodeY - 9), line);
    if (!isLast) canvas.drawLine(Offset(x, nodeY + 9), Offset(x, size.height), line);

    if (pulsing) {
      canvas.drawCircle(
        Offset(x, nodeY),
        13,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = color,
      );
    }
    canvas.drawCircle(Offset(x, nodeY), 7, Paint()..color = filled ? color : AppColors.surface);
    canvas.drawCircle(
      Offset(x, nodeY),
      7,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _RailPainter old) =>
      old.color != color || old.filled != filled || old.pulsing != pulsing;
}
