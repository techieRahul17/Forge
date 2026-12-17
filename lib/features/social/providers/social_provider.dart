import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/social.dart';
import '../../../data/models/workout.dart';
import '../../../data/repositories/social_repository.dart';

class StoryNotifier extends StateNotifier<List<Story>> {
  StoryNotifier(this._repo) : super(_repo.loadStories());

  final SocialRepository _repo;

  Future<void> post(Story story, {Uint8List? photo}) async {
    if (photo != null) await _repo.saveStoryPhoto(story, photo);
    state = await _repo.post(story);
  }

  Uint8List? photo(Story story) =>
      story.background == StoryBackground.photo ? _repo.storyPhoto(story) : null;

  /// Turns a finished session into a shareable card. The stat on the card is
  /// pulled from the log, so a story is always evidence rather than a claim.
  Future<Story> shareWorkout(WorkoutSession session, String authorName, {String body = ''}) async {
    final story = Story(
      id: const Uuid().v4(),
      authorId: 'me',
      authorName: authorName,
      kind: StoryKind.workout,
      createdAt: DateTime.now(),
      headline: '${session.title} done',
      stat: switch (session.activity) {
        final a? when a.distanceM >= 10 => '${Fmt.km(a.distanceM)} km',
        final a? => Fmt.clock(a.movingSec),
        null => Fmt.kg(session.totalVolume, compactStyle: true),
      },
      statLabel: switch (session.activity) {
        final a? when a.distanceM >= 10 => 'in ${Fmt.clock(a.movingSec)}',
        _? => 'moving',
        null => 'total volume',
      },
      body: body,
      accentIndex: 0,
      background: StoryBackground.avatar,
    );
    await post(story);
    return story;
  }

  Future<Story> sharePr(String exerciseName, double value, String authorName) async {
    final story = Story(
      id: const Uuid().v4(),
      authorId: 'me',
      authorName: authorName,
      kind: StoryKind.pr,
      createdAt: DateTime.now(),
      headline: 'New $exerciseName PR',
      stat: '${Fmt.dec1(value)} kg',
      statLabel: 'estimated 1RM',
      accentIndex: 1,
      background: StoryBackground.avatar,
    );
    await post(story);
    return story;
  }

  Future<Story> shareWeighIn(double deltaKg, int weeks, String authorName) async {
    final story = Story(
      id: const Uuid().v4(),
      authorId: 'me',
      authorName: authorName,
      kind: StoryKind.weighIn,
      createdAt: DateTime.now(),
      headline: deltaKg < 0 ? 'Down ${Fmt.dec1(deltaKg.abs())} kg' : 'Up ${Fmt.dec1(deltaKg)} kg',
      stat: '${Fmt.signed(deltaKg)} kg',
      statLabel: 'in $weeks weeks',
      accentIndex: 0,
      background: StoryBackground.avatar,
    );
    await post(story);
    return story;
  }

  Future<void> react(String storyId) async {
    state = await _repo.react(storyId);
  }

  Future<void> markViewed(String storyId) async {
    state = await _repo.markViewed(storyId);
  }

  /// Takes down one of your own stories before its 24 hours are up.
  Future<void> remove(String storyId) async {
    state = await _repo.removeStory(storyId);
  }
}

final storiesProvider = StateNotifierProvider<StoryNotifier, List<Story>>(
  (ref) => StoryNotifier(ref.watch(socialRepositoryProvider)),
);

final myStoriesProvider = Provider<List<Story>>(
  (ref) => ref.watch(storiesProvider).where((s) => s.authorId == 'me').toList(),
);

/// One author's live stories, in the order they were posted.
class StoryBundle {
  const StoryBundle({
    required this.authorId,
    required this.authorName,
    required this.avatarSeed,
    required this.stories,
  });

  final String authorId;
  final String authorName;
  final int avatarSeed;
  final List<Story> stories;

  bool get isMine => authorId == 'me';
  bool get allViewed => stories.every((s) => s.viewed);
  DateTime get latest => stories.last.createdAt;

  /// Where the viewer should open: the first unseen story, like Instagram.
  int get startIndex {
    final i = stories.indexWhere((s) => !s.viewed);
    return i < 0 ? 0 : i;
  }
}

/// Stories grouped per author for the rail and the full-screen viewer.
///
/// Ordered the way a story tray is expected to be: you first, then anyone with
/// something unseen (newest first), then the ones you have already watched.
final storyBundlesProvider = Provider<List<StoryBundle>>((ref) {
  final stories = ref.watch(storiesProvider);

  final grouped = <String, List<Story>>{};
  for (final s in stories) {
    grouped.putIfAbsent(s.authorId, () => []).add(s);
  }

  final bundles = [
    for (final entry in grouped.entries)
      StoryBundle(
        authorId: entry.key,
        authorName: entry.value.first.authorName,
        avatarSeed: entry.value.first.avatarSeed,
        // storiesProvider sorts newest-first; a bundle plays oldest-first.
        stories: entry.value.reversed.toList(),
      ),
  ];

  bundles.sort((a, b) {
    if (a.isMine != b.isMine) return a.isMine ? -1 : 1;
    if (a.allViewed != b.allViewed) return a.allViewed ? 1 : -1;
    return b.latest.compareTo(a.latest);
  });
  return bundles;
});

class ChatNotifier extends StateNotifier<List<ChatThread>> {
  ChatNotifier(this._repo) : super(_repo.loadThreads());

  final SocialRepository _repo;

  Future<void> send(
    String threadId,
    String text, {
    String? attachedStat,
    String? replyToStory,
  }) async {
    if (text.trim().isEmpty && attachedStat == null) return;
    state = await _repo.send(
      threadId,
      ChatMessage(
        id: const Uuid().v4(),
        text: text.trim(),
        mine: true,
        sentAt: DateTime.now(),
        attachedStat: attachedStat,
        replyToStory: replyToStory,
      ),
    );
  }

  /// Toggles an emoji on a message — tapping the same one again removes it.
  Future<void> react(String threadId, String messageId, String emoji) async {
    final thread = state.where((t) => t.id == threadId).firstOrNull;
    final current = thread?.messages.where((m) => m.id == messageId).firstOrNull?.reaction;
    state = await _repo.reactToMessage(threadId, messageId, current == emoji ? null : emoji);
  }

  Future<void> markRead(String threadId) async {
    state = await _repo.markRead(threadId);
  }

  /// Opens a conversation with someone, or leaves the existing one alone.
  Future<void> openThread({
    required String threadId,
    required String peerName,
    int peerAvatarSeed = 0,
  }) async {
    state = await _repo.ensureThread(
      threadId: threadId,
      peerName: peerName,
      peerAvatarSeed: peerAvatarSeed,
    );
  }

  Future<void> closeThread(String threadId) async {
    state = await _repo.removeThread(threadId);
  }
}

/// Private 1:1 messaging. Local-only today — swap `SocialRepository`'s bodies
/// for network calls and this notifier is unchanged.
final chatProvider = StateNotifierProvider<ChatNotifier, List<ChatThread>>(
  (ref) => ChatNotifier(ref.watch(socialRepositoryProvider)),
);

final threadProvider = Provider.family<ChatThread?, String>(
  (ref, id) => ref.watch(chatProvider).where((t) => t.id == id).firstOrNull,
);

final unreadCountProvider = Provider<int>(
  (ref) => ref.watch(chatProvider).fold(0, (sum, t) => sum + t.unread),
);
