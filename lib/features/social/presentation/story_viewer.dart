import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_x.dart';
import '../../../data/models/friends.dart';
import '../../../data/models/social.dart';
import '../../../services/avatar/avatar_view.dart';
import '../../arena/presentation/game_widgets.dart';
import '../providers/friends_provider.dart';
import '../../profile/providers/profile_provider.dart';
import '../providers/social_provider.dart';
import 'story_card.dart';
import '../../../core/feedback/fx.dart';

/// Full-screen story viewer.
///
/// The interaction model people already know from Instagram: segmented
/// progress bars along the top, one per story; auto-advance; tap the right side
/// to skip forward and the left to go back; press and hold to pause; swipe down
/// to close. Horizontal swipes move between *authors*, which is why stories are
/// grouped into bundles rather than played as one flat list.
Future<void> showStoryViewer(BuildContext context, {required int bundleIndex}) {
  return Navigator.of(context, rootNavigator: true).push(
    PageRouteBuilder<void>(
      opaque: true,
      barrierColor: Colors.black,
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (_, _, _) => StoryViewer(initialBundle: bundleIndex),
      transitionsBuilder: (_, animation, _, child) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: Tween(
            begin: 0.92,
            end: 1.0,
          ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
          child: child,
        ),
      ),
    ),
  );
}

class StoryViewer extends ConsumerStatefulWidget {
  const StoryViewer({super.key, required this.initialBundle});

  final int initialBundle;

  @override
  ConsumerState<StoryViewer> createState() => _StoryViewerState();
}

class _StoryViewerState extends ConsumerState<StoryViewer> with SingleTickerProviderStateMixin {
  static const _perStory = Duration(seconds: 5);

  late final PageController _pages;
  late final AnimationController _progress;
  final _reply = TextEditingController();
  final _replyFocus = FocusNode();

  late int _bundle = widget.initialBundle;
  int _story = 0;

  /// Snapshot taken once on open. Marking stories viewed mutates the provider,
  /// and re-reading it mid-playback would reorder the bundles under our feet.
  late final List<StoryBundle> _bundles = ref.read(storyBundlesProvider);

  final _cardKey = GlobalKey();

  Future<void> _delete(Story story) async {
    _progress.stop();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this story?'),
        content: const Text('It comes down now instead of after 24 hours.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.pinkInk),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) {
      _progress.forward();
      return;
    }
    Fx.delete();
    await ref.read(storiesProvider.notifier).remove(story.id);
    if (mounted) Navigator.of(context).maybePop();
  }

  @override
  void initState() {
    super.initState();
    _pages = PageController(initialPage: widget.initialBundle);
    _progress = AnimationController(vsync: this, duration: _perStory)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) _next();
      });

    _story = _current.startIndex;
    _replyFocus.addListener(() {
      // Typing a reply should hold the story still.
      _replyFocus.hasFocus ? _progress.stop() : _progress.forward();
    });
    _play();
  }

  @override
  void dispose() {
    _pages.dispose();
    _progress.dispose();
    _reply.dispose();
    _replyFocus.dispose();
    super.dispose();
  }

  StoryBundle get _current => _bundles[_bundle.clamp(0, _bundles.length - 1)];
  Story get _story0 => _current.stories[_story.clamp(0, _current.stories.length - 1)];

  void _play() {
    _progress.forward(from: 0);
    // Seen state persists, so the rail dims correctly once you back out.
    Future.microtask(() => ref.read(storiesProvider.notifier).markViewed(_story0.id));
  }

  void _next() {
    if (_story < _current.stories.length - 1) {
      setState(() => _story++);
      _play();
    } else if (_bundle < _bundles.length - 1) {
      _pages.nextPage(duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
    } else {
      Navigator.of(context).maybePop();
    }
  }

  void _prev() {
    if (_story > 0) {
      setState(() => _story--);
      _play();
    } else if (_bundle > 0) {
      _pages.previousPage(duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
    } else {
      _progress.forward(from: 0);
    }
  }

  void _onBundleChanged(int index) {
    Fx.snap();
    setState(() {
      _bundle = index;
      _story = _bundles[index].startIndex;
    });
    _play();
  }

  Future<void> _sendReply() async {
    final text = _reply.text.trim();
    if (text.isEmpty) return;

    final authorId = _current.authorId;
    final isFriend = ref.read(friendsProvider).stateOf(authorId) == FriendState.friends;

    if (!isFriend) {
      _reply.clear();
      _replyFocus.unfocus();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Add ${_current.authorName} as a friend to reply.'),
          action: SnackBarAction(label: 'Find them', onPressed: () => context.push(Routes.friends)),
        ),
      );
      return;
    }

    await ref
        .read(chatProvider.notifier)
        .send(threadIdFor(authorId), text, replyToStory: _story0.headline);
    if (!mounted) return;
    Fx.success();
    _reply.clear();
    _replyFocus.unfocus();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Replied to ${_current.authorName}.'),
        action: SnackBarAction(
          label: 'Open chat',
          onPressed: () => context.push(Routes.chatThread(threadIdFor(authorId))),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_bundles.isEmpty) {
      return const Scaffold(backgroundColor: Colors.black, body: SizedBox.shrink());
    }

    return Scaffold(
      backgroundColor: Colors.black,
      resizeToAvoidBottomInset: true,
      body: PageView.builder(
        controller: _pages,
        itemCount: _bundles.length,
        onPageChanged: _onBundleChanged,
        itemBuilder: (context, index) {
          // Only the visible bundle plays; neighbours render their first card
          // so the horizontal swipe has something behind it.
          final active = index == _bundle;
          final bundle = _bundles[index];
          final story = bundle
              .stories[active ? _story.clamp(0, bundle.stories.length - 1) : bundle.startIndex];
          return _StoryPage(
            cardKey: active ? _cardKey : null,
            onDelete: () => _delete(story),
            bundle: bundle,
            story: story,
            storyIndex: active ? _story : bundle.startIndex,
            progress: _progress,
            active: active,
            onNext: _next,
            onPrev: _prev,
            onPause: _progress.stop,
            onResume: () {
              if (!_replyFocus.hasFocus) _progress.forward();
            },
            onClose: () => Navigator.of(context).maybePop(),
            reply: _reply,
            replyFocus: _replyFocus,
            onSendReply: _sendReply,
            onReact: () async {
              Fx.success();
              await ref.read(storiesProvider.notifier).react(story.id);
            },
          );
        },
      ),
    );
  }
}

class _StoryPage extends ConsumerWidget {
  const _StoryPage({
    required this.cardKey,
    required this.onDelete,
    required this.bundle,
    required this.story,
    required this.storyIndex,
    required this.progress,
    required this.active,
    required this.onNext,
    required this.onPrev,
    required this.onPause,
    required this.onResume,
    required this.onClose,
    required this.reply,
    required this.replyFocus,
    required this.onSendReply,
    required this.onReact,
  });

  final StoryBundle bundle;
  final Story story;
  final int storyIndex;
  final Animation<double> progress;
  final bool active;
  final VoidCallback onNext;
  final VoidCallback onPrev;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final VoidCallback onClose;
  final TextEditingController reply;
  final FocusNode replyFocus;
  final Future<void> Function() onSendReply;
  final Future<void> Function() onReact;

  /// Set on the page being shown, so its card can be saved as an image.
  final GlobalKey? cardKey;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return GestureDetector(
      // Swipe down to dismiss, the way every story UI behaves.
      onVerticalDragEnd: (details) {
        if ((details.primaryVelocity ?? 0) > 260) onClose();
      },
      onLongPressStart: (_) => onPause(),
      onLongPressEnd: (_) => onResume(),
      onTapUp: (details) {
        if (replyFocus.hasFocus) {
          replyFocus.unfocus();
          return;
        }
        final third = MediaQuery.of(context).size.width / 3;
        details.globalPosition.dx < third ? onPrev() : onNext();
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          // ---- The card: the same one the composer previewed ----
          Positioned.fill(
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(Gap.sm, Gap.xl, Gap.sm, 64),
                child: Center(
                  child: AspectRatio(
                    aspectRatio: StoryCard.width / StoryCard.height,
                    child: ClipRRect(
                      borderRadius: Radii.rLg,
                      child: RepaintBoundary(
                        key: cardKey,
                        child: StoryCard(
                          story: story,
                          photo: ref.read(storiesProvider.notifier).photo(story),
                          spec: bundle.isMine
                              ? ref.watch(avatarSpecProvider)
                              : AvatarChip.specForSeed(story.avatarSeed),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Legibility scrims, top and bottom.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 180,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.black.withValues(alpha: 0.55), Colors.transparent],
                ),
              ),
            ),
          ),

          // ---- Header: progress bars, author, close ----
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.md),
              child: Column(
                children: [
                  Row(
                    children: [
                      for (var i = 0; i < bundle.stories.length; i++)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: _Segment(
                              // Segments before the current one are full,
                              // after it empty, and the current one animates.
                              state: i < storyIndex
                                  ? 1
                                  : i > storyIndex
                                  ? 0
                                  : null,
                              progress: progress,
                              active: active,
                            ),
                          ),
                        ),
                    ],
                  ),
                  Gap.h12,
                  Row(
                    children: [
                      if (bundle.isMine)
                        const MyAvatarChip(size: 34)
                      else
                        AvatarChip(seed: bundle.avatarSeed, size: 34),
                      Gap.w12,
                      Expanded(
                        child: Row(
                          children: [
                            Flexible(
                              child: Text(
                                bundle.isMine ? 'Your story' : bundle.authorName,
                                style: AppType.body(14.5, w: FontWeight.w800, c: Colors.white),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Gap.w8,
                            Text(
                              Dates.relative(story.createdAt),
                              style: AppType.body(12, c: Colors.white54),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, color: Colors.white),
                        onPressed: onClose,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // ---- Footer: reply + react ----
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              child: Padding(
                padding: EdgeInsets.only(
                  left: Gap.md,
                  right: Gap.md,
                  bottom: MediaQuery.of(context).viewInsets.bottom > 0
                      ? MediaQuery.of(context).viewInsets.bottom + Gap.md
                      : Gap.md,
                ),
                child: bundle.isMine
                    ? Row(
                        children: [
                          Icon(
                            Icons.local_fire_department_rounded,
                            size: 18,
                            color: AppColors.pink,
                          ),
                          Gap.w8,
                          Expanded(
                            child: Text(
                              story.reactions == 1 ? '1 reaction' : '${story.reactions} reactions',
                              style: AppType.body(13, w: FontWeight.w700, c: Colors.white70),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () {
                              onPause();
                              shareStoryImage(context, cardKey!, story).whenComplete(onResume);
                            },
                            icon: const Icon(Icons.ios_share_rounded, color: Colors.white),
                            label: Text(
                              'Share',
                              style: AppType.body(14, w: FontWeight.w700, c: Colors.white),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Delete this story',
                            icon: const Icon(Icons.delete_outline_rounded, color: Colors.white),
                            onPressed: onDelete,
                          ),
                        ],
                      )
                    : Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: reply,
                              focusNode: replyFocus,
                              textCapitalization: TextCapitalization.sentences,
                              style: AppType.body(14, c: Colors.white),
                              onSubmitted: (_) => onSendReply(),
                              decoration: InputDecoration(
                                isDense: true,
                                filled: true,
                                fillColor: Colors.white.withValues(alpha: 0.10),
                                hintText: 'Reply to ${bundle.authorName}',
                                hintStyle: AppType.body(14, c: Colors.white54),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: Gap.lg,
                                  vertical: Gap.md,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(99),
                                  borderSide: const BorderSide(color: Colors.white24),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(99),
                                  borderSide: const BorderSide(color: Colors.white24),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(99),
                                  borderSide: const BorderSide(color: Colors.white),
                                ),
                              ),
                            ),
                          ),
                          Gap.w8,
                          IconButton(
                            tooltip: 'React',
                            icon: Icon(
                              Icons.local_fire_department_rounded,
                              color: AppColors.pink,
                              size: 28,
                            ),
                            onPressed: onReact,
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One progress segment. [state] is 1 for played, 0 for pending, or null for
/// the one currently running, which follows the shared controller.
class _Segment extends StatelessWidget {
  const _Segment({required this.state, required this.progress, required this.active});

  final double? state;
  final Animation<double> progress;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: SizedBox(
        height: 2.5,
        child: Stack(
          children: [
            Container(color: Colors.white24),
            if (state != null)
              FractionallySizedBox(
                widthFactor: state,
                child: Container(color: Colors.white),
              )
            else
              AnimatedBuilder(
                animation: progress,
                builder: (context, _) => FractionallySizedBox(
                  widthFactor: active ? progress.value : 0,
                  child: Container(color: Colors.white),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
