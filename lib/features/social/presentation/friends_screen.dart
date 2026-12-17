import 'package:flutter/material.dart';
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
import '../../../data/models/friends.dart';
import '../../../services/avatar/avatar_view.dart';
import '../providers/friends_provider.dart';
import '../../../core/feedback/fx.dart';

/// Friends, requests and discovery.
///
/// Everything is local today — there is no server to deliver a request to
/// another device — so the seeded directory starts with two requests already
/// waiting on you, and the accept flow opens a real conversation you can
/// actually type into.
class FriendsScreen extends ConsumerWidget {
  const FriendsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final friends = ref.watch(friendsProvider);
    final pending = friends.pendingCount;

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('People'),
          bottom: TabBar(
            indicatorColor: AppColors.pinkInk,
            indicatorSize: TabBarIndicatorSize.label,
            labelColor: AppColors.pinkInk,
            unselectedLabelColor: AppColors.textLow,
            tabs: [
              Tab(text: 'Friends  ${friends.friends.length}'),
              Tab(text: pending > 0 ? 'Requests  $pending' : 'Requests'),
              const Tab(text: 'Discover'),
            ],
          ),
        ),
        body: const TabBarView(children: [_FriendsTab(), _RequestsTab(), _DiscoverTab()]),
      ),
    );
  }
}

// ----------------------------------------------------------------- friends

class _FriendsTab extends ConsumerWidget {
  const _FriendsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final friends = ref.watch(friendsProvider).friends;

    if (friends.isEmpty) {
      return GdEmptyState(
        icon: Icons.group_rounded,
        title: 'No friends yet',
        message:
            'Find people in Discover and send a request. Accepted requests '
            'open a chat straight away.',
        action: GdButton(
          label: 'Discover people',
          icon: Icons.person_search_rounded,
          accent: AppColors.pink,
          onPressed: () => DefaultTabController.of(context).animateTo(2),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.lg, Gap.lg, Gap.xxl),
      itemCount: friends.length,
      separatorBuilder: (_, _) => Gap.h8,
      itemBuilder: (context, i) {
        final p = friends[i];
        return _PersonCard(
          person: p,
          onTap: () => context.push(Routes.chatThread(threadIdFor(p.id))),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              GdIconButton(
                icon: Icons.chat_bubble_rounded,
                tooltip: 'Message',
                accent: AppColors.pink,
                filled: true,
                size: 36,
                onPressed: () => context.push(Routes.chatThread(threadIdFor(p.id))),
              ),
              Gap.w8,
              GdIconButton(
                icon: Icons.person_remove_rounded,
                tooltip: 'Remove friend',
                size: 36,
                onPressed: () => _confirmRemove(context, ref, p),
              ),
            ],
          ),
        );
      },
    );
  }

  void _confirmRemove(BuildContext context, WidgetRef ref, Person p) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Remove ${p.name}?'),
        content: const Text(
          'You will stop being friends and your conversation will be deleted. '
          'You can always send another request later.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              Fx.delete();
              ref.read(friendsProvider.notifier).remove(p.id);
              Navigator.pop(dialogContext);
            },
            child: Text('Remove', style: TextStyle(color: AppColors.pinkInk)),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- requests

class _RequestsTab extends ConsumerWidget {
  const _RequestsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(friendsProvider);
    final notifier = ref.read(friendsProvider.notifier);
    final incoming = state.incoming;
    final outgoing = state.outgoing;

    if (incoming.isEmpty && outgoing.isEmpty) {
      return const GdEmptyState(
        icon: Icons.mark_email_read_rounded,
        title: 'Nothing pending',
        message: 'Friend requests you send or receive will show up here.',
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.lg, Gap.lg, Gap.xxl),
      children: [
        if (incoming.isNotEmpty) ...[
          GdSectionHeader(
            title: 'Waiting on you',
            subtitle: '${incoming.length} request${incoming.length == 1 ? '' : 's'}',
          ),
          for (final p in incoming) ...[
            _PersonCard(
              person: p,
              accent: AppColors.pink,
              note: state.links[p.id]?.message ?? '',
              footer: Row(
                children: [
                  Expanded(
                    child: GdButton(
                      label: 'Accept',
                      icon: Icons.check_rounded,
                      accent: AppColors.pink,
                      compact: true,
                      expanded: true,
                      onPressed: () async {
                        await notifier.accept(p.id);
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('You and ${p.name} are friends now.'),
                            action: SnackBarAction(
                              label: 'Message',
                              onPressed: () => context.push(Routes.chatThread(threadIdFor(p.id))),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  Gap.w8,
                  Expanded(
                    child: GdButton(
                      label: 'Decline',
                      style: GdButtonStyle.secondary,
                      compact: true,
                      expanded: true,
                      onPressed: () => notifier.decline(p.id),
                    ),
                  ),
                ],
              ),
            ),
            Gap.h8,
          ],
          Gap.h16,
        ],
        if (outgoing.isNotEmpty) ...[
          const GdSectionHeader(title: 'Sent', subtitle: 'Waiting on them'),
          for (final p in outgoing) ...[
            _PersonCard(
              person: p,
              trailing: GdButton(
                label: 'Cancel',
                style: GdButtonStyle.ghost,
                compact: true,
                onPressed: () => notifier.cancelRequest(p.id),
              ),
            ),
            Gap.h8,
          ],
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------- discover

class _DiscoverTab extends ConsumerStatefulWidget {
  const _DiscoverTab();

  @override
  ConsumerState<_DiscoverTab> createState() => _DiscoverTabState();
}

class _DiscoverTabState extends ConsumerState<_DiscoverTab> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final results = ref.watch(personSearchProvider(_search.text));
    final notifier = ref.read(friendsProvider.notifier);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.lg, Gap.lg, Gap.sm),
          child: TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Search people',
              prefixIcon: Icon(Icons.search_rounded, color: AppColors.textLow),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () => setState(_search.clear),
                    ),
            ),
          ),
        ),
        Expanded(
          child: results.isEmpty
              ? const GdEmptyState(
                  icon: Icons.person_search_rounded,
                  title: 'Nobody left to add',
                  message: 'You have already connected with everyone here.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, Gap.xxl),
                  itemCount: results.length,
                  separatorBuilder: (_, _) => Gap.h8,
                  itemBuilder: (context, i) {
                    final p = results[i];
                    return _PersonCard(
                      person: p,
                      trailing: GdButton(
                        label: 'Add',
                        icon: Icons.person_add_rounded,
                        accent: AppColors.pink,
                        compact: true,
                        onPressed: () => _requestSheet(context, notifier, p),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  void _requestSheet(BuildContext context, FriendsNotifier notifier, Person p) {
    final note = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(
          left: Gap.xl,
          right: Gap.xl,
          top: Gap.xl,
          bottom: MediaQuery.of(sheetContext).viewInsets.bottom + Gap.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AvatarChip(seed: p.avatarSeed, size: 52),
                Gap.w12,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.name, style: Theme.of(sheetContext).textTheme.headlineSmall),
                      Text(p.headline, style: Theme.of(sheetContext).textTheme.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
            Gap.h24,
            TextField(
              controller: note,
              maxLength: 140,
              decoration: const InputDecoration(hintText: 'Say something (optional)'),
            ),
            Gap.h8,
            GdButton(
              label: 'Send request',
              icon: Icons.send_rounded,
              accent: AppColors.pink,
              expanded: true,
              onPressed: () {
                notifier.sendRequest(p.id, message: note.text.trim());
                Fx.success();
                Navigator.pop(sheetContext);
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text('Request sent to ${p.name}.')));
              },
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ shared

class _PersonCard extends StatelessWidget {
  const _PersonCard({
    required this.person,
    this.trailing,
    this.footer,
    this.note = '',
    this.accent,
    this.onTap,
  });

  final Person person;
  final Widget? trailing;
  final Widget? footer;
  final String note;
  final Color? accent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GdCard(
      onTap: onTap,
      padding: const EdgeInsets.all(Gap.md),
      child: Column(
        children: [
          Row(
            children: [
              AvatarChip(seed: person.avatarSeed, size: 46),
              Gap.w12,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(person.name, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      person.headline,
                      style: Theme.of(context).textTheme.bodySmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(Icons.emoji_events_rounded, size: 11, color: AppColors.limeInk),
                        Gap.w4,
                        Text('${person.trophies}', style: AppType.label()),
                        Gap.w12,
                        Icon(
                          Icons.local_fire_department_rounded,
                          size: 11,
                          color: AppColors.pinkInk,
                        ),
                        Gap.w4,
                        Text('${person.streak}d', style: AppType.label()),
                      ],
                    ),
                  ],
                ),
              ),
              if (trailing != null) ...[Gap.w8, trailing!],
            ],
          ),
          if (note.isNotEmpty) ...[
            Gap.h12,
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(Gap.md - 2),
              decoration: BoxDecoration(color: AppColors.surfaceHi, borderRadius: Radii.rSm),
              child: Text('“$note”', style: AppType.body(12.5, h: 1.4, c: AppColors.textMid)),
            ),
          ],
          if (footer != null) ...[Gap.h12, footer!],
        ],
      ),
    );
  }
}

/// Relative time helper reused by the request rows.
String friendRequestAge(DateTime at) => Dates.relative(at);
