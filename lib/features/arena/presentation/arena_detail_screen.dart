import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_x.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../core/widgets/gd_card.dart';
import '../../../core/widgets/gd_stats.dart';
import '../../../data/models/social.dart';
import '../../../services/avatar/avatar_view.dart';
import '../providers/arena_provider.dart';
import 'arena_screen.dart';

/// Full leaderboard for one room, with the gap to the person directly ahead
/// called out — that number is what makes people train.
class ArenaDetailScreen extends ConsumerWidget {
  const ArenaDetailScreen({super.key, required this.challengeId});

  final String challengeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final challenge = ref.watch(arenaProvider).where((c) => c.id == challengeId).firstOrNull;

    if (challenge == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const GdEmptyState(
          icon: Icons.error_outline_rounded,
          title: 'Room not found',
          message: 'You may have left it.',
        ),
      );
    }

    final accent = ArenaScreen.accents[challenge.accentIndex % ArenaScreen.accents.length];
    final board = challenge.leaderboard;
    final me = challenge.me;
    final myIndex = board.indexWhere((m) => m.isMe);
    final ahead = myIndex > 0 ? board[myIndex - 1] : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(challenge.title),
        actions: [
          IconButton(
            icon: Icon(Icons.logout_rounded, color: AppColors.pinkInk),
            tooltip: 'Leave room',
            onPressed: () async {
              await ref.read(arenaProvider.notifier).leave(challenge.id);
              if (context.mounted) context.pop();
            },
          ),
          Gap.w8,
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.xxl),
        children: [
          GdCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(challenge.metric.label, style: AppType.label()),
                Gap.h8,
                Text(
                  me == null ? '—' : '${Fmt.compact(me.score)} ${challenge.metric.unit}',
                  style: AppType.metric(38, c: AppColors.ink(accent)),
                ),
                Gap.h4,
                Text(
                  ahead == null
                      ? 'You are leading this room.'
                      : '${Fmt.compact(ahead.score - (me?.score ?? 0))} '
                            '${challenge.metric.unit} behind ${ahead.name}.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                if (challenge.goal > 0) ...[
                  Gap.h16,
                  Row(
                    children: [
                      Text('Room target', style: AppType.label()),
                      const Spacer(),
                      Text(
                        '${Fmt.compact(me?.score ?? 0)} / ${Fmt.compact(challenge.goal)}',
                        style: AppType.body(12, w: FontWeight.w700, c: AppColors.ink(accent)),
                      ),
                    ],
                  ),
                  Gap.h8,
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: ((me?.score ?? 0) / challenge.goal).clamp(0, 1),
                      minHeight: 8,
                      backgroundColor: AppColors.stroke,
                      color: accent,
                    ),
                  ),
                ],
                Gap.h16,
                Row(
                  children: [
                    Icon(Icons.timer_outlined, size: 15, color: AppColors.ink(accent)),
                    Gap.w4,
                    Text(
                      Dates.countdown(challenge.timeLeft),
                      style: AppType.body(12.5, w: FontWeight.w700, c: AppColors.ink(accent)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Gap.h24,

          const GdSectionHeader(title: 'Leaderboard'),
          for (var i = 0; i < board.length; i++)
            _LeaderRow(
              rank: i + 1,
              member: board[i],
              accent: accent,
              metric: challenge.metric,
              max: board.isEmpty ? 1 : board.first.score,
            ).animate(delay: (i * 50).ms).fadeIn().slideX(begin: 0.06, end: 0),

          Gap.h24,
          if (challenge.joinCode.isNotEmpty)
            GdCard(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Invite code', style: AppType.label()),
                        Gap.h4,
                        Text(challenge.joinCode, style: AppType.metric(24, c: AppColors.textHi)),
                      ],
                    ),
                  ),
                  GdButton(
                    label: 'Copy',
                    icon: Icons.copy_rounded,
                    style: GdButtonStyle.secondary,
                    compact: true,
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: challenge.joinCode));
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(const SnackBar(content: Text('Invite code copied')));
                    },
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _LeaderRow extends StatelessWidget {
  const _LeaderRow({
    required this.rank,
    required this.member,
    required this.accent,
    required this.metric,
    required this.max,
  });

  final int rank;
  final ArenaMember member;
  final Color accent;
  final ChallengeMetric metric;
  final double max;

  @override
  Widget build(BuildContext context) {
    final medal = switch (rank) {
      1 => AppColors.lime,
      2 => AppColors.textHi,
      3 => AppColors.textMid,
      _ => AppColors.textLow,
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.sm),
      child: GdCard(
        padding: const EdgeInsets.all(Gap.md),
        selected: member.isMe,
        child: Row(
          children: [
            SizedBox(
              width: 26,
              child: Text(
                '$rank',
                style: AppType.metric(16, c: medal),
                textAlign: TextAlign.center,
              ),
            ),
            Gap.w8,
            AvatarChip(seed: member.avatarSeed, size: 38, accent: member.isMe ? accent : null),
            Gap.w12,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        member.isMe ? 'You' : member.name,
                        style: AppType.body(
                          14,
                          w: FontWeight.w700,
                          c: member.isMe ? AppColors.ink(accent) : AppColors.textHi,
                        ),
                      ),
                      if (member.streak > 0) ...[
                        Gap.w8,
                        Icon(Icons.whatshot_rounded, size: 12, color: AppColors.pinkInk),
                        Text(
                          '${member.streak}',
                          style: AppType.body(11, w: FontWeight.w700, c: AppColors.pinkInk),
                        ),
                      ],
                    ],
                  ),
                  Gap.h4,
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: max == 0 ? 0 : (member.score / max).clamp(0, 1),
                      minHeight: 5,
                      backgroundColor: AppColors.stroke,
                      color: member.isMe ? accent : AppColors.textLow,
                    ),
                  ),
                ],
              ),
            ),
            Gap.w12,
            Text(
              '${Fmt.compact(member.score)} ${metric.unit}',
              style: AppType.body(12.5, w: FontWeight.w700, c: AppColors.textMid),
            ),
          ],
        ),
      ),
    );
  }
}
