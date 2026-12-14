import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_x.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../core/widgets/gd_card.dart';
import '../../../core/widgets/gd_stats.dart';
import '../../../data/models/social.dart';
import '../providers/arena_provider.dart';
import 'game_widgets.dart';

/// One room: where you stand, the gap to the person ahead, and the full board.
class ArenaDetailScreen extends ConsumerWidget {
  const ArenaDetailScreen({super.key, required this.challengeId});

  final String challengeId;

  Future<void> _leave(BuildContext context, WidgetRef ref, Challenge c) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Leave ${c.title}?'),
        content: const Text('The room disappears from your arena. Your workouts stay.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Stay')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('Leave', style: TextStyle(color: AppColors.pinkInk)),
          ),
        ],
      ),
    );
    if (yes != true || !context.mounted) return;
    final arena = ref.read(arenaProvider.notifier);
    context.canPop() ? context.pop() : context.go(Routes.arena);
    await arena.leave(c.id);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(arenaProvider).where((c) => c.id == challengeId).firstOrNull;
    if (c == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const GdEmptyState(
          icon: Icons.groups_rounded,
          title: 'Room not found',
          message: 'You may have left it.',
        ),
      );
    }

    final board = c.leaderboard;
    final me = c.me;
    final top = board.isEmpty ? 0.0 : board.first.score;

    return Scaffold(
      appBar: AppBar(
        actions: [
          PopupMenuButton<void>(
            tooltip: 'More',
            icon: const Icon(Icons.more_horiz_rounded),
            itemBuilder: (_) => [
              PopupMenuItem(
                onTap: () => _leave(context, ref, c),
                child: Text('Leave room', style: TextStyle(color: AppColors.pinkInk)),
              ),
            ],
          ),
          Gap.w8,
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.huge),
        children: [
          Text(c.title, style: AppType.display(34, h: 0.98)),
          if (c.description.isNotEmpty) ...[
            Gap.h8,
            Text(c.description, style: Theme.of(context).textTheme.bodyMedium),
          ],
          Gap.h16,
          GdCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(c.metric.label, style: AppType.label())),
                    Text(
                      c.isLive ? Dates.countdown(c.timeLeft) : 'Finished',
                      style: AppType.body(
                        13,
                        w: FontWeight.w700,
                        c: c.isLive ? AppColors.pinkInk : AppColors.textMid,
                      ),
                    ),
                  ],
                ),
                Gap.h8,
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          c.metric.show(me?.score ?? 0),
                          style: AppType.metric(44, c: AppColors.limeInk),
                        ),
                      ),
                    ),
                    if (c.myRank > 0 && board.length > 1) ...[Gap.w12, RankTag(c.myRank)],
                  ],
                ),
                Gap.h4,
                Text(c.standingLine, style: AppType.body(15, w: FontWeight.w600)),
                if (c.goal > 0) ...[
                  Gap.h16,
                  GameBar((me?.score ?? 0) / c.goal),
                  Gap.h8,
                  Text(
                    (me?.score ?? 0) >= c.goal
                        ? 'Target of ${c.metric.show(c.goal)} reached'
                        : 'Target ${c.metric.show(c.goal)}',
                    style: AppType.label(),
                  ),
                ],
              ],
            ),
          ),
          Gap.h32,
          const GdSectionHeader(title: 'Leaderboard'),
          for (final (i, m) in board.indexed)
            BoardRow(rank: i + 1, member: m, metric: c.metric, top: top),
          if (c.joinCode.isNotEmpty && c.isLive) ...[
            Gap.h32,
            GdCard(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Room code', style: AppType.label()),
                        Gap.h4,
                        SelectableText(c.joinCode, style: AppType.metric(26)),
                      ],
                    ),
                  ),
                  GdButton(
                    label: 'Copy',
                    icon: Icons.copy_rounded,
                    style: GdButtonStyle.secondary,
                    compact: true,
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: c.joinCode));
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(const SnackBar(content: Text('Room code copied')));
                    },
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
