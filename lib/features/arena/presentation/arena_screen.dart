import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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
import '../../../data/models/social.dart';
import '../../../services/avatar/avatar_view.dart';
import '../../rewards/providers/rewards_provider.dart';
import '../providers/arena_provider.dart';
import 'ladder_screen.dart';

/// Competition rooms. Scores are pulled from what the user actually logged, so
/// the leaderboard cannot be gamed from inside the app.
class ArenaScreen extends ConsumerWidget {
  const ArenaScreen({super.key});

  static const accents = [
    AppColors.plasma,
    AppColors.ember,
    AppColors.aqua,
    AppColors.volt,
    AppColors.rose,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final challenges = ref.watch(arenaProvider);
    final live = challenges.where((c) => c.isLive).toList();
    final ended = challenges.where((c) => !c.isLive).toList();
    final standing = ref.watch(ladderStandingProvider);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            backgroundColor: AppColors.void0.withValues(alpha: 0.9),
            title: const Text('Arena'),
            actions: [
              GdIconButton(
                icon: Icons.stairs_rounded,
                tooltip: 'The ladder',
                accent: standing.arena.accent,
                onPressed: () => context.push(Routes.ladder),
              ),
              Gap.w8,
              GdIconButton(
                icon: Icons.group_add_rounded,
                tooltip: 'Join with a code',
                accent: AppColors.plasma,
                onPressed: () => _joinDialog(context, ref),
              ),
              Gap.w16,
            ],
          ),
          // The ladder is the arena's headline: rooms come and go, the climb
          // is permanent.
          SliverToBoxAdapter(
            child: GestureDetector(
              onTap: () => context.push(Routes.ladder),
              child: ArenaBanner(standing: standing, compact: true),
            ),
          ),
          const SliverToBoxAdapter(child: Gap.h24),
          if (challenges.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: GdEmptyState(
                icon: Icons.emoji_events_rounded,
                title: 'No rooms yet',
                message: 'Create a challenge or join one with a code to start competing.',
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, 100),
              sliver: SliverList.list(children: [
                if (live.isNotEmpty) ...[
                  const GdSectionHeader(title: 'Live', subtitle: 'Running right now'),
                  for (final c in live) ...[_ChallengeCard(challenge: c), Gap.h12],
                  Gap.h12,
                ],
                if (ended.isNotEmpty) ...[
                  const GdSectionHeader(title: 'Finished'),
                  for (final c in ended) ...[
                    Opacity(opacity: 0.6, child: _ChallengeCard(challenge: c)),
                    Gap.h12,
                  ],
                ],
              ]),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.plasma,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: Text('New challenge',
            style: AppType.body(14, w: FontWeight.w800, c: Colors.white)),
        onPressed: () => _createSheet(context, ref),
      ),
    );
  }

  void _joinDialog(BuildContext context, WidgetRef ref) {
    final controller = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surfaceHi,
        title: const Text('Join a room'),
        content: TextField(
          controller: controller,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(hintText: 'Invite code (e.g. IRON34)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () async {
              await ref
                  .read(arenaProvider.notifier)
                  .join(controller.text, ref.read(myNameProvider));
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('Join'),
          ),
        ],
      ),
    );
  }

  void _createSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _CreateChallengeSheet(
        onCreate: (title, description, metric, days, goal) async {
          final challenge = await ref.read(arenaProvider.notifier).create(
                title: title,
                description: description,
                metric: metric,
                length: Duration(days: days),
                goal: goal,
                myName: ref.read(myNameProvider),
              );
          if (context.mounted) {
            Navigator.of(context).pop();
            context.push(Routes.arenaDetail(challenge.id));
          }
        },
      ),
    );
  }
}

class _ChallengeCard extends StatelessWidget {
  const _ChallengeCard({required this.challenge});

  final Challenge challenge;

  @override
  Widget build(BuildContext context) {
    final accent = ArenaScreen.accents[challenge.accentIndex % ArenaScreen.accents.length];
    final board = challenge.leaderboard;
    final me = challenge.me;

    return GdCard(
      accent: accent,
      onTap: () => context.push(Routes.arenaDetail(challenge.id)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(challenge.title,
                    style: Theme.of(context).textTheme.headlineSmall),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: Gap.sm + 2, vertical: 3),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text('#${challenge.myRank}',
                    style: AppType.body(12, w: FontWeight.w800, c: accent)),
              ),
            ],
          ),
          Gap.h4,
          Text(challenge.metric.label, style: AppType.overline()),
          if (challenge.description.isNotEmpty) ...[
            Gap.h8,
            Text(challenge.description, style: Theme.of(context).textTheme.bodySmall),
          ],
          Gap.h16,

          // Top three, with the user always visible even when further down.
          for (final entry in board.take(3).toList().asMap().entries)
            _MiniRow(rank: entry.key + 1, member: entry.value, accent: accent),
          if (me != null && challenge.myRank > 3)
            _MiniRow(rank: challenge.myRank, member: me, accent: accent),

          const Divider(height: Gap.xl),
          Row(
            children: [
              Icon(Icons.timer_outlined, size: 14, color: accent),
              Gap.w4,
              Text(Dates.countdown(challenge.timeLeft),
                  style: AppType.body(12, w: FontWeight.w700, c: accent)),
              const Spacer(),
              Text('${challenge.members.length} in the room',
                  style: AppType.overline()),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniRow extends StatelessWidget {
  const _MiniRow({required this.rank, required this.member, required this.accent});

  final int rank;
  final ArenaMember member;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.sm),
      child: Row(
        children: [
          SizedBox(
            width: 22,
            child: Text('$rank',
                style: AppType.body(12.5,
                    w: FontWeight.w800,
                    c: rank == 1 ? AppColors.gold : AppColors.textLow)),
          ),
          AvatarChip(seed: member.avatarSeed, size: 26),
          Gap.w8,
          Expanded(
            child: Text(
              member.isMe ? 'You' : member.name,
              style: AppType.body(13.5,
                  w: member.isMe ? FontWeight.w800 : FontWeight.w600,
                  c: member.isMe ? accent : AppColors.textHi),
            ),
          ),
          Text(Fmt.compact(member.score),
              style: AppType.body(13, w: FontWeight.w700, c: AppColors.textMid)),
        ],
      ),
    );
  }
}

class _CreateChallengeSheet extends StatefulWidget {
  const _CreateChallengeSheet({required this.onCreate});

  final Future<void> Function(
    String title,
    String description,
    ChallengeMetric metric,
    int days,
    double goal,
  ) onCreate;

  @override
  State<_CreateChallengeSheet> createState() => _CreateChallengeSheetState();
}

class _CreateChallengeSheetState extends State<_CreateChallengeSheet> {
  final _title = TextEditingController();
  final _description = TextEditingController();
  ChallengeMetric _metric = ChallengeMetric.volumeKg;
  int _days = 7;
  double _goal = 50000;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: Gap.xl,
        right: Gap.xl,
        top: Gap.xl,
        bottom: MediaQuery.of(context).viewInsets.bottom + Gap.xl,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('New challenge', style: Theme.of(context).textTheme.headlineMedium),
            Gap.h16,
            TextField(
              controller: _title,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(hintText: 'Room name'),
            ),
            Gap.h12,
            TextField(
              controller: _description,
              decoration: const InputDecoration(hintText: 'What are the stakes?'),
            ),
            Gap.h24,
            Text('SCORED ON', style: AppType.overline()),
            Gap.h8,
            Wrap(
              spacing: Gap.sm,
              runSpacing: Gap.sm,
              children: [
                for (final m in ChallengeMetric.values)
                  GestureDetector(
                    onTap: () => setState(() => _metric = m),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: Gap.md, vertical: Gap.sm),
                      decoration: BoxDecoration(
                        color: _metric == m
                            ? AppColors.plasma.withValues(alpha: 0.16)
                            : AppColors.surface,
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(
                            color: _metric == m ? AppColors.plasma : AppColors.stroke),
                      ),
                      child: Text(
                        m.label,
                        style: AppType.body(12.5,
                            w: FontWeight.w600,
                            c: _metric == m ? AppColors.plasma : AppColors.textMid),
                      ),
                    ),
                  ),
              ],
            ),
            Gap.h24,
            Row(
              children: [
                Text('LENGTH', style: AppType.overline()),
                const Spacer(),
                Text('$_days days',
                    style: AppType.body(13, w: FontWeight.w800, c: AppColors.plasmaInk)),
              ],
            ),
            Slider(
              value: _days.toDouble(),
              min: 3,
              max: 60,
              onChanged: (v) => setState(() => _days = v.round()),
            ),
            Row(
              children: [
                Text('TARGET', style: AppType.overline()),
                const Spacer(),
                Text('${Fmt.compact(_goal)} ${_metric.unit}',
                    style: AppType.body(13, w: FontWeight.w800, c: AppColors.plasmaInk)),
              ],
            ),
            Slider(
              value: _goal,
              min: 10,
              max: 200000,
              onChanged: (v) => setState(() => _goal = v),
            ),
            Gap.h16,
            GdButton(
              label: 'Create room',
              icon: Icons.emoji_events_rounded,
              accent: AppColors.plasma,
              expanded: true,
              onPressed: _title.text.trim().isEmpty
                  ? null
                  : () => widget.onCreate(
                        _title.text.trim(),
                        _description.text.trim(),
                        _metric,
                        _days,
                        _goal,
                      ),
            ),
          ],
        ),
      ),
    );
  }
}
