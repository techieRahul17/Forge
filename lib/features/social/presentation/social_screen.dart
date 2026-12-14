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
import '../../../data/models/social.dart';
import '../../../services/avatar/avatar_view.dart';
import '../providers/friends_provider.dart';
import '../providers/social_provider.dart';
import 'story_composer.dart';
import 'story_viewer.dart';

/// Stories and private messages — the "share progress" and "talk privately"
/// halves of the social side, kept in one place with two tabs.
class SocialScreen extends ConsumerWidget {
  const SocialScreen({super.key});

  static const accents = [
    AppColors.volt,
    AppColors.ember,
    AppColors.plasma,
    AppColors.aqua,
    AppColors.rose,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(pendingRequestCountProvider);

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: AppColors.volt,
          foregroundColor: const Color(0xFF0A1400),
          icon: const Icon(Icons.add_rounded),
          label: Text(
            'Post a story',
            style: AppType.body(14, w: FontWeight.w800, c: const Color(0xFF0A1400)),
          ),
          onPressed: () => showStoryComposer(context),
        ),
        appBar: AppBar(
          title: const Text('Social'),
          actions: [
            Stack(
              alignment: Alignment.topRight,
              children: [
                GdIconButton(
                  icon: Icons.group_rounded,
                  tooltip: 'People',
                  accent: AppColors.plasma,
                  filled: pending > 0,
                  onPressed: () => context.push(Routes.friends),
                ),
                if (pending > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                      color: AppColors.rose,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: AppColors.void0, width: 1.5),
                    ),
                    child: Text(
                      '$pending',
                      style: AppType.body(9, w: FontWeight.w800, c: Colors.white),
                    ),
                  ),
              ],
            ),
            Gap.w16,
          ],
          bottom: TabBar(
            indicatorColor: AppColors.voltInk,
            indicatorSize: TabBarIndicatorSize.label,
            labelColor: AppColors.voltInk,
            unselectedLabelColor: AppColors.textLow,
            tabs: const [
              Tab(text: 'Stories'),
              Tab(text: 'Messages'),
            ],
          ),
        ),
        body: const TabBarView(children: [_StoriesTab(), _MessagesTab()]),
      ),
    );
  }
}

class _StoriesTab extends ConsumerWidget {
  const _StoriesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stories = ref.watch(storiesProvider);

    if (stories.isEmpty) {
      return GdEmptyState(
        icon: Icons.auto_stories_rounded,
        title: 'No stories yet',
        message:
            'Share a session, a weigh-in or just a thought. '
            'Stories expire after 24 hours.',
        action: GdButton(
          label: 'Post a story',
          icon: Icons.add_rounded,
          onPressed: () => showStoryComposer(context),
        ),
      );
    }

    final bundles = ref.watch(storyBundlesProvider);

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.lg, Gap.lg, 96),
      itemCount: stories.length + 1,
      separatorBuilder: (_, _) => Gap.h16,
      itemBuilder: (context, i) {
        if (i == 0) return _SocialStoryRail(bundles: bundles);
        final story = stories[i - 1];
        return _StoryCard(
          story: story,
          // Tapping the feed card opens the same full-screen viewer the rail
          // uses, positioned on that author.
          onOpen: () {
            final index = bundles.indexWhere((b) => b.authorId == story.authorId);
            if (index >= 0) showStoryViewer(context, bundleIndex: index);
          },
        );
      },
    );
  }
}

/// Horizontal tray of everyone with something live.
class _SocialStoryRail extends StatelessWidget {
  const _SocialStoryRail({required this.bundles});

  final List<StoryBundle> bundles;

  @override
  Widget build(BuildContext context) {
    if (bundles.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 92,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: bundles.length,
        separatorBuilder: (_, _) => Gap.w12,
        itemBuilder: (context, i) {
          final b = bundles[i];
          return GestureDetector(
            onTap: () => showStoryViewer(context, bundleIndex: i),
            child: SizedBox(
              width: 66,
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(2.5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: b.allViewed ? null : AppColors.gVolt,
                      border: b.allViewed ? Border.all(color: AppColors.stroke) : null,
                    ),
                    child: AvatarChip(seed: b.avatarSeed, size: 54),
                  ),
                  Gap.h4,
                  Text(
                    b.isMine ? 'You' : b.authorName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.body(
                      10.5,
                      w: b.allViewed ? FontWeight.w500 : FontWeight.w700,
                      c: b.allViewed ? AppColors.textMid : AppColors.textHi,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// A story is a generated stat card, not a photo — the number is the point.
class _StoryCard extends ConsumerWidget {
  const _StoryCard({required this.story, this.onOpen});

  final Story story;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = SocialScreen.accents[story.accentIndex % SocialScreen.accents.length];

    return GdCard(
      padding: EdgeInsets.zero,
      accent: accent,
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(Gap.md),
            child: Row(
              children: [
                AvatarChip(seed: story.avatarSeed, size: 34),
                Gap.w12,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        story.authorId == 'me' ? 'You' : story.authorName,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(Dates.relative(story.createdAt), style: AppType.overline()),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: Gap.sm, vertical: 2),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(_kindLabel(story.kind), style: AppType.overline(c: accent)),
                ),
                // Only your own stories can be taken down early.
                if (story.authorId == 'me') ...[
                  Gap.w4,
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Delete story',
                    icon: Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.textLow),
                    onPressed: () => _confirmDelete(context, ref, story),
                  ),
                ],
              ],
            ),
          ),

          // The generated card.
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: Gap.xxl, horizontal: Gap.xl),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [accent.withValues(alpha: 0.28), accent.withValues(alpha: 0.06)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(story.headline.toUpperCase(), style: AppType.overline(c: AppColors.textHi)),
                Gap.h8,
                Text(story.stat, style: AppType.metric(44, c: AppColors.textHi)),
                Gap.h4,
                Text(story.statLabel, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(Gap.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (story.body.isNotEmpty) ...[
                  Text(story.body, style: Theme.of(context).textTheme.bodyLarge),
                  Gap.h12,
                ],
                Row(
                  children: [
                    InkWell(
                      onTap: () => ref.read(storiesProvider.notifier).react(story.id),
                      borderRadius: BorderRadius.circular(99),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: Gap.sm, vertical: Gap.xs),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.local_fire_department_rounded,
                              size: 18,
                              color: AppColors.rose,
                            ),
                            Gap.w4,
                            Text(
                              '${story.reactions}',
                              style: AppType.body(13, w: FontWeight.w700, c: AppColors.textMid),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Spacer(),
                    // Only friends can be messaged, and the thread is derived
                    // from the story's author — this used to open one
                    // hardcoded conversation no matter whose story it was.
                    if (story.authorId != 'me')
                      Consumer(
                        builder: (context, ref, _) {
                          final friends = ref.watch(friendsProvider);
                          final isFriend = friends.stateOf(story.authorId) == FriendState.friends;
                          return TextButton(
                            onPressed: () => isFriend
                                ? context.push(Routes.chatThread(threadIdFor(story.authorId)))
                                : context.push(Routes.friends),
                            child: Text(
                              isFriend ? 'Message' : 'Add friend',
                              style: AppType.body(13, w: FontWeight.w700, c: accent),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _confirmDelete(BuildContext context, WidgetRef ref, Story story) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete this story?'),
        content: const Text('It will disappear for everyone immediately.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              ref.read(storiesProvider.notifier).remove(story.id);
              Navigator.pop(dialogContext);
            },
            child: Text('Delete', style: TextStyle(color: AppColors.roseInk)),
          ),
        ],
      ),
    );
  }

  static String _kindLabel(StoryKind kind) => switch (kind) {
    StoryKind.workout => 'WORKOUT',
    StoryKind.meal => 'NUTRITION',
    StoryKind.pr => 'PR',
    StoryKind.weighIn => 'WEIGH-IN',
    StoryKind.text => 'NOTE',
  };
}

class _MessagesTab extends ConsumerWidget {
  const _MessagesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final threads = ref.watch(chatProvider);

    if (threads.isEmpty) {
      return GdEmptyState(
        icon: Icons.forum_rounded,
        title: 'No conversations',
        message:
            'Accepting a friend request opens a chat. Find someone to '
            'train alongside.',
        action: GdButton(
          label: 'Find people',
          icon: Icons.person_search_rounded,
          accent: AppColors.plasma,
          onPressed: () => context.push(Routes.friends),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(Gap.lg),
      itemCount: threads.length,
      separatorBuilder: (_, _) => Gap.h8,
      itemBuilder: (context, i) {
        final t = threads[i];
        final last = t.last;
        return GdCard(
          padding: const EdgeInsets.all(Gap.md),
          onTap: () => context.push(Routes.chatThread(t.id)),
          child: Row(
            children: [
              Stack(
                children: [
                  AvatarChip(seed: t.peerAvatarSeed, size: 46),
                  if (t.online)
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: AppColors.volt,
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.surface, width: 2),
                        ),
                      ),
                    ),
                ],
              ),
              Gap.w12,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(t.peerName, style: Theme.of(context).textTheme.titleMedium),
                        ),
                        if (last != null)
                          Text(Dates.relative(last.sentAt), style: AppType.overline()),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      last?.text ?? 'Say hello',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.body(
                        12.5,
                        w: t.unread > 0 ? FontWeight.w700 : FontWeight.w400,
                        c: t.unread > 0 ? AppColors.textHi : AppColors.textMid,
                      ),
                    ),
                  ],
                ),
              ),
              if (t.unread > 0) ...[
                Gap.w8,
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.volt,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    '${t.unread}',
                    style: AppType.body(11, w: FontWeight.w800, c: const Color(0xFF0A1400)),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
