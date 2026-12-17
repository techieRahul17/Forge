import 'dart:convert';
import 'dart:typed_data';

import '../models/social.dart';
import '../seed/social_seed.dart';
import 'local_store.dart';

/// Arena + stories + private chat.
///
/// Today everything is local (Hive) with seeded rivals. To go multiplayer,
/// replace the bodies of these methods with network calls — the providers and
/// widgets above never touch storage directly.
class SocialRepository {
  SocialRepository(this._store);
  final LocalStore _store;

  /// Fills the box with demo rivals/stories the first time the app runs.
  Future<void> seedIfEmpty() async {
    if (_store.getBool(LocalStore.kSeeded)) return;
    await saveChallenges(SocialSeed.challenges());
    await saveStories(SocialSeed.stories());
    await saveThreads(SocialSeed.threads());
    await _store.putBool(LocalStore.kSeeded, true);
  }

  // ---- Arena ----

  List<Challenge> loadChallenges() {
    final raw = _store.getList(LocalStore.kChallenges);
    if (raw.isEmpty) return SocialSeed.challenges();
    return raw.map(Challenge.fromJson).toList();
  }

  Future<void> saveChallenges(List<Challenge> challenges) =>
      _store.putList(LocalStore.kChallenges, challenges.map((c) => c.toJson()).toList());

  /// Writes the user's live totals into every room they are in, so the
  /// leaderboard always reflects real logged work.
  /// Writes your score into every room. [score] gets the whole challenge,
  /// because only what was logged while the room was open may count.
  Future<List<Challenge>> syncMyScores(double Function(Challenge c) score) async {
    final updated = [
      for (final c in loadChallenges())
        c.copyWith(members: [for (final m in c.members) m.isMe ? m.copyWith(score: score(c)) : m]),
    ];
    await saveChallenges(updated);
    return updated;
  }

  Future<List<Challenge>> joinByCode(String code, String myName) async {
    final all = loadChallenges();
    final idx = all.indexWhere((c) => c.joinCode.toUpperCase() == code.trim().toUpperCase());
    if (idx < 0) return all;
    final c = all[idx];
    if (c.members.any((m) => m.isMe)) return all;
    all[idx] = c.copyWith(
      members: [
        ...c.members,
        ArenaMember(id: 'me', name: myName, score: 0, isMe: true),
      ],
    );
    await saveChallenges(all);
    return all;
  }

  Future<List<Challenge>> createChallenge(Challenge challenge) async {
    final all = [challenge, ...loadChallenges()];
    await saveChallenges(all);
    return all;
  }

  Future<List<Challenge>> leave(String challengeId) async {
    final all = loadChallenges()..removeWhere((c) => c.id == challengeId);
    await saveChallenges(all);
    return all;
  }

  // ---- Stories ----

  List<Story> loadStories() {
    final raw = _store.getList(LocalStore.kStories);
    final stories = raw.isEmpty ? SocialSeed.stories() : raw.map(Story.fromJson).toList();
    final live = stories.where((s) => !s.isExpired).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    // A photo goes when its story does.
    for (final s in stories) {
      if (s.isExpired && s.background == StoryBackground.photo) _store.delete(s.photoKey);
    }
    return live;
  }

  Uint8List? storyPhoto(Story story) {
    final raw = _store.getString(story.photoKey);
    return raw == null ? null : base64Decode(raw);
  }

  Future<void> saveStoryPhoto(Story story, Uint8List bytes) =>
      _store.putString(story.photoKey, base64Encode(bytes));

  Future<void> saveStories(List<Story> stories) =>
      _store.putList(LocalStore.kStories, stories.map((s) => s.toJson()).toList());

  Future<List<Story>> post(Story story) async {
    final all = [story, ...loadStories()];
    await saveStories(all);
    return all;
  }

  Future<List<Story>> react(String storyId) async {
    final all = loadStories()
        .map((s) => s.id == storyId ? s.copyWith(reactions: s.reactions + 1) : s)
        .toList();
    await saveStories(all);
    return all;
  }

  Future<List<Story>> markViewed(String storyId) async {
    final all = loadStories().map((s) => s.id == storyId ? s.copyWith(viewed: true) : s).toList();
    await saveStories(all);
    return all;
  }

  // ---- Private chat ----

  List<ChatThread> loadThreads() {
    final raw = _store.getList(LocalStore.kThreads);
    final threads = raw.isEmpty ? SocialSeed.threads() : raw.map(ChatThread.fromJson).toList();
    threads.sort((a, b) {
      final at = a.last?.sentAt ?? DateTime(2000);
      final bt = b.last?.sentAt ?? DateTime(2000);
      return bt.compareTo(at);
    });
    return threads;
  }

  Future<void> saveThreads(List<ChatThread> threads) =>
      _store.putList(LocalStore.kThreads, threads.map((t) => t.toJson()).toList());

  /// Opens a conversation with someone, if one is not already open.
  ///
  /// Called when a friend request is accepted, which is what makes "we are
  /// friends now" and "I can message them" the same event rather than two
  /// things the user has to do separately.
  Future<List<ChatThread>> ensureThread({
    required String threadId,
    required String peerName,
    int peerAvatarSeed = 0,
  }) async {
    final all = loadThreads();
    if (all.any((t) => t.id == threadId)) return all;
    final next = [
      ChatThread(
        id: threadId,
        peerName: peerName,
        peerAvatarSeed: peerAvatarSeed,
        messages: const [],
      ),
      ...all,
    ];
    await saveThreads(next);
    return next;
  }

  Future<List<ChatThread>> removeThread(String threadId) async {
    final all = loadThreads()..removeWhere((t) => t.id == threadId);
    await saveThreads(all);
    return all;
  }

  Future<List<Story>> removeStory(String storyId) async {
    await _store.delete(Story.photoKeyFor(storyId));
    final all = loadStories()..removeWhere((s) => s.id == storyId);
    await saveStories(all);
    return all;
  }

  Future<List<ChatThread>> send(String threadId, ChatMessage message) async {
    final all = loadThreads()
        .map((t) => t.id == threadId ? t.copyWith(messages: [...t.messages, message]) : t)
        .toList();
    await saveThreads(all);
    return all;
  }

  /// Sticks (or clears) an emoji on one message.
  Future<List<ChatThread>> reactToMessage(String threadId, String messageId, String? emoji) async {
    final all = loadThreads().map((t) {
      if (t.id != threadId) return t;
      return t.copyWith(
        messages: [
          for (final m in t.messages)
            if (m.id == messageId) m.copyWith(reaction: emoji, clearReaction: emoji == null) else m,
        ],
      );
    }).toList();
    await saveThreads(all);
    return all;
  }

  Future<List<ChatThread>> markRead(String threadId) async {
    final all = loadThreads().map((t) {
      if (t.id != threadId) return t;
      // copyWith, not a hand-rolled constructor call: rebuilding the message
      // field by field silently drops anything added to the model later.
      return t.copyWith(
        messages: [for (final m in t.messages) m.read ? m : m.copyWith(read: true)],
      );
    }).toList();
    await saveThreads(all);
    return all;
  }
}
