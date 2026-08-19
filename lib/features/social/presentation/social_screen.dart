import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_x.dart';
import '../../../core/widgets/gd_card.dart';
import '../../../core/widgets/gd_stats.dart';
import '../../../data/models/social.dart';
import '../../../services/avatar/avatar_view.dart';
import '../providers/social_provider.dart';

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
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Social'),
          bottom: TabBar(
            indicatorColor: AppColors.voltInk,
            indicatorSize: TabBarIndicatorSize.label,
            labelColor: AppColors.voltInk,
            unselectedLabelColor: AppColors.textLow,
            tabs: const [Tab(text: 'Stories'), Tab(text: 'Messages')],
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
      return const GdEmptyState(
        icon: Icons.auto_stories_rounded,
        title: 'No stories yet',
        message: 'Finish a workout and share it — stories expire after 24 hours.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(Gap.lg),
      itemCount: stories.length,
      separatorBuilder: (_, _) => Gap.h16,
      itemBuilder: (context, i) => _StoryCard(story: stories[i]),
    );
  }
}

/// A story is a generated stat card, not a photo — the number is the point.
class _StoryCard extends ConsumerWidget {
  const _StoryCard({required this.story});

  final Story story;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent =
        SocialScreen.accents[story.accentIndex % SocialScreen.accents.length];

    return GdCard(
      padding: EdgeInsets.zero,
      accent: accent,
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
                      Text(story.authorId == 'me' ? 'You' : story.authorName,
                          style: Theme.of(context).textTheme.titleMedium),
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
                Text(story.headline.toUpperCase(),
                    style: AppType.overline(c: AppColors.textHi)),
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
                        padding: const EdgeInsets.symmetric(
                            horizontal: Gap.sm, vertical: Gap.xs),
                        child: Row(
                          children: [
                            const Icon(Icons.local_fire_department_rounded,
                                size: 18, color: AppColors.rose),
                            Gap.w4,
                            Text('${story.reactions}',
                                style: AppType.body(13,
                                    w: FontWeight.w700, c: AppColors.textMid)),
                          ],
                        ),
                      ),
                    ),
                    const Spacer(),
                    if (story.authorId != 'me')
                      TextButton(
                        onPressed: () => context.push(Routes.chatThread('t_arjun')),
                        child: Text('Message',
                            style: AppType.body(13, w: FontWeight.w700, c: accent)),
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
      return const GdEmptyState(
        icon: Icons.forum_rounded,
        title: 'No conversations',
        message: 'Messages from people in your arena rooms land here.',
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
                          child: Text(t.peerName,
                              style: Theme.of(context).textTheme.titleMedium),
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
                      style: AppType.body(12.5,
                          w: t.unread > 0 ? FontWeight.w700 : FontWeight.w400,
                          c: t.unread > 0 ? AppColors.textHi : AppColors.textMid),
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
                  child: Text('${t.unread}',
                      style: AppType.body(11,
                          w: FontWeight.w800, c: const Color(0xFF0A1400))),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
