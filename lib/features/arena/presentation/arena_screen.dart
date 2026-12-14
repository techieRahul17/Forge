import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_x.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../core/widgets/gd_card.dart';
import '../../../core/widgets/gd_stats.dart';
import '../../../data/models/achievement.dart';
import '../../../data/models/rewards.dart';
import '../../../data/models/social.dart';
import '../../rewards/providers/rewards_provider.dart';
import '../providers/arena_provider.dart';
import 'game_widgets.dart';
import 'ladder_screen.dart';

/// The game's front page: your rank, what you have banked, and the rooms you
/// compete in. Everything here is scored from what was actually logged.
class ArenaScreen extends ConsumerWidget {
  const ArenaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final challenges = ref.watch(arenaProvider);
    final live = challenges.where((c) => c.isLive).toList();
    final ended = challenges.where((c) => !c.isLive).toList();

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(pinned: true, backgroundColor: AppColors.void0, title: const Text('Arena')),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.huge),
            sliver: SliverList.list(
              children: [
                ArenaBanner(
                  standing: ref.watch(ladderStandingProvider),
                  onTap: () => context.push(Routes.ladder),
                ),
                Gap.h12,
                const _Banked(),
                Gap.h32,
                const GdSectionHeader(
                  title: 'Rooms',
                  subtitle: 'Only what you log while a room is open counts',
                ),
                Row(
                  children: [
                    Expanded(
                      child: GdButton(
                        label: 'New room',
                        icon: Icons.add_rounded,
                        expanded: true,
                        onPressed: () => _create(context, ref),
                      ),
                    ),
                    Gap.w8,
                    Expanded(
                      child: GdButton(
                        label: 'Join',
                        icon: Icons.vpn_key_rounded,
                        style: GdButtonStyle.secondary,
                        expanded: true,
                        onPressed: () =>
                            showDialog<void>(context: context, builder: (_) => const _JoinDialog()),
                      ),
                    ),
                  ],
                ),
                Gap.h16,
                if (challenges.isEmpty)
                  const GdEmptyState(
                    icon: Icons.groups_rounded,
                    title: 'No rooms yet',
                    message: 'Start one and share its code, or join a friend\'s.',
                  ),
                if (live.isNotEmpty)
                  ResponsiveGrid(
                    minTileWidth: 320,
                    children: [for (final c in live) _RoomCard(challenge: c)],
                  ),
                if (ended.isNotEmpty) ...[
                  Gap.h32,
                  const GdSectionHeader(title: 'Finished'),
                  for (final c in ended) ...[_EndedRow(challenge: c), Gap.h8],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final id = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      useSafeArea: true,
      builder: (_) => const _CreateRoomSheet(),
    );
    if (id != null && context.mounted) context.push(Routes.arenaDetail(id));
  }
}

/// Badges and cheats, side by side: what you have earned and what it paid.
class _Banked extends ConsumerWidget {
  const _Banked();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rewards = ref.watch(rewardsProvider);
    final next = ref.watch(achievementsProvider).where((a) => !a.unlocked).firstOrNull;
    final cheats = [
      for (final (kind, n) in [(CheatKind.meal, rewards.meals), (CheatKind.day, rewards.days)])
        if (n > 0) kind.counted(n),
    ];
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: GdCard(
              onTap: () => context.push(Routes.rewards),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (next == null)
                    const Medal(icon: Icons.done_all_rounded, metal: AppColors.lime, size: 44)
                  else
                    Medal.badge(next, size: 44),
                  Gap.h12,
                  Text('Badges', style: Theme.of(context).textTheme.titleLarge),
                  Text(
                    '${rewards.unlockedAt.length} of ${Achievement.catalog.length}'
                    '${next == null ? '' : ', next is ${next.achievement.title}'}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
          Gap.w12,
          Expanded(
            child: GdCard(
              onTap: () => context.push(Routes.cheats),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: 44,
                    child: Icon(CheatKind.meal.icon, size: 34, color: AppColors.pinkInk),
                  ),
                  Gap.h12,
                  Text('Cheats', style: Theme.of(context).textTheme.titleLarge),
                  Text(
                    cheats.isEmpty ? 'None banked yet' : cheats.join(', '),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoomCard extends StatelessWidget {
  const _RoomCard({required this.challenge});

  final Challenge challenge;

  @override
  Widget build(BuildContext context) {
    final c = challenge;
    final board = c.leaderboard;
    final top = board.isEmpty ? 0.0 : board.first.score;
    return GdCard(
      onTap: () => context.push(Routes.arenaDetail(c.id)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(c.title, style: Theme.of(context).textTheme.headlineSmall)),
              Gap.w8,
              if (c.myRank > 0 && board.length > 1) RankTag(c.myRank),
            ],
          ),
          Gap.h4,
          Text.rich(
            TextSpan(
              text: '${c.metric.label}, ',
              style: AppType.body(13, c: AppColors.textMid),
              children: [
                TextSpan(
                  text: Dates.countdown(c.timeLeft),
                  style: AppType.body(13, w: FontWeight.w700, c: AppColors.pinkInk),
                ),
              ],
            ),
          ),
          Gap.h12,
          for (final (i, m) in board.indexed)
            if (i < 3 || m.isMe)
              BoardRow(rank: i + 1, member: m, metric: c.metric, top: top, dense: true),
          Gap.h8,
          Text(c.standingLine, style: AppType.body(14, w: FontWeight.w600)),
        ],
      ),
    );
  }
}

class _EndedRow extends StatelessWidget {
  const _EndedRow({required this.challenge});

  final Challenge challenge;

  @override
  Widget build(BuildContext context) {
    final winner = challenge.leaderboard.firstOrNull;
    return GdCard(
      onTap: () => context.push(Routes.arenaDetail(challenge.id)),
      padding: const EdgeInsets.all(Gap.md),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(challenge.title, style: Theme.of(context).textTheme.titleMedium),
                Text(
                  winner == null || winner.isMe ? 'You won' : '${winner.name} won',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          if (challenge.myRank > 0) RankTag(challenge.myRank),
        ],
      ),
    );
  }
}

class _JoinDialog extends ConsumerStatefulWidget {
  const _JoinDialog();

  @override
  ConsumerState<_JoinDialog> createState() => _JoinDialogState();
}

class _JoinDialogState extends ConsumerState<_JoinDialog> {
  final _code = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    final code = _code.text.trim();
    if (code.isEmpty) return;
    final ok = await ref.read(arenaProvider.notifier).join(code, ref.read(myNameProvider));
    if (!mounted) return;
    ok
        ? Navigator.pop(context)
        : setState(() => _error = 'No room has that code. Check it with your friend.');
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Join a room'),
    content: TextField(
      controller: _code,
      autofocus: true,
      textCapitalization: TextCapitalization.characters,
      decoration: InputDecoration(labelText: 'Room code', errorText: _error, errorMaxLines: 2),
      onChanged: (_) => setState(() => _error = null),
      onSubmitted: (_) => _join(),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      TextButton(onPressed: _code.text.trim().isEmpty ? null : _join, child: const Text('Join')),
    ],
  );
}

class _CreateRoomSheet extends ConsumerStatefulWidget {
  const _CreateRoomSheet();

  @override
  ConsumerState<_CreateRoomSheet> createState() => _CreateRoomSheetState();
}

class _CreateRoomSheetState extends ConsumerState<_CreateRoomSheet> {
  final _title = TextEditingController();
  final _description = TextEditingController();
  ChallengeMetric _metric = ChallengeMetric.workouts;
  int _days = 7;
  late double _goal = _metric.goals.first;
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    setState(() => _busy = true);
    final room = await ref
        .read(arenaProvider.notifier)
        .create(
          title: _title.text.trim(),
          description: _description.text.trim(),
          metric: _metric,
          length: Duration(days: _days),
          goal: _goal,
          myName: ref.read(myNameProvider),
        );
    if (mounted) Navigator.pop(context, room.id);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      Gap.xl,
      Gap.xl,
      Gap.xl,
      MediaQuery.viewInsetsOf(context).bottom + Gap.xl,
    ),
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('New room', style: Theme.of(context).textTheme.headlineMedium),
          Gap.h16,
          TextField(
            controller: _title,
            maxLength: 30,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'Name', counterText: ''),
          ),
          Gap.h12,
          TextField(
            controller: _description,
            maxLength: 80,
            decoration: const InputDecoration(
              labelText: 'What is at stake? Optional',
              counterText: '',
            ),
          ),
          Gap.h24,
          const GdSectionHeader(title: 'Scored on'),
          _pills(ChallengeMetric.playable, _metric, (m) => m.label, (m) {
            _metric = m;
            _goal = m.goals.first;
          }),
          Gap.h24,
          const GdSectionHeader(title: 'Runs for'),
          _pills(const [3, 7, 14, 30], _days, (d) => '$d days', (d) => _days = d),
          Gap.h24,
          const GdSectionHeader(title: 'Target for each person'),
          _pills(_metric.goals, _goal, _metric.show, (g) => _goal = g),
          Gap.h24,
          GdButton(
            label: 'Create room',
            expanded: true,
            loading: _busy,
            onPressed: _title.text.trim().isEmpty || _busy ? null : _create,
          ),
        ],
      ),
    ),
  );

  Widget _pills<T>(List<T> all, T chosen, String Function(T) label, void Function(T) pick) => Wrap(
    spacing: Gap.sm,
    runSpacing: Gap.sm,
    children: [
      for (final v in all)
        GdPill(label: label(v), selected: v == chosen, onTap: () => setState(() => pick(v))),
    ],
  );
}
