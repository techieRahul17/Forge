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

  Future<void> post(Story story) async {
    state = await _repo.post(story);
  }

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
      stat: Fmt.kg(session.totalVolume, compactStyle: true),
      statLabel: 'total volume',
      body: body,
      accentIndex: 0,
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
      accentIndex: 3,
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
}

final storiesProvider = StateNotifierProvider<StoryNotifier, List<Story>>(
  (ref) => StoryNotifier(ref.watch(socialRepositoryProvider)),
);

final myStoriesProvider = Provider<List<Story>>(
  (ref) => ref.watch(storiesProvider).where((s) => s.authorId == 'me').toList(),
);

class ChatNotifier extends StateNotifier<List<ChatThread>> {
  ChatNotifier(this._repo) : super(_repo.loadThreads());

  final SocialRepository _repo;

  Future<void> send(String threadId, String text, {String? attachedStat}) async {
    if (text.trim().isEmpty && attachedStat == null) return;
    state = await _repo.send(
      threadId,
      ChatMessage(
        id: const Uuid().v4(),
        text: text.trim(),
        mine: true,
        sentAt: DateTime.now(),
        attachedStat: attachedStat,
      ),
    );
  }

  Future<void> markRead(String threadId) async {
    state = await _repo.markRead(threadId);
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
