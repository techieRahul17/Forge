import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../../../data/models/friends.dart';
import '../../../data/repositories/friends_repository.dart';
import 'social_provider.dart';

/// Thread id for a person. One deterministic rule, so a conversation is always
/// findable from a person and vice versa.
String threadIdFor(String personId) => 't_$personId';

class FriendsNotifier extends StateNotifier<FriendsState> {
  FriendsNotifier(this._repo, this._ref) : super(_repo.load());

  final FriendsRepository _repo;
  final Ref _ref;

  Future<void> _set(String personId, FriendState next, {String message = ''}) async {
    state = await _repo.setState(state, personId, next, message: message);
  }

  /// Ask to connect.
  Future<void> sendRequest(String personId, {String message = ''}) =>
      _set(personId, FriendState.outgoing, message: message);

  /// Take back a request you sent.
  Future<void> cancelRequest(String personId) => _set(personId, FriendState.none);

  /// Say yes. This also opens the conversation, so "accepted" and "can message"
  /// are one action rather than two.
  Future<void> accept(String personId) async {
    await _set(personId, FriendState.friends);
    final person = state.person(personId);
    if (person == null) return;
    await _ref
        .read(chatProvider.notifier)
        .openThread(
          threadId: threadIdFor(personId),
          peerName: person.name,
          peerAvatarSeed: person.avatarSeed,
        );
  }

  Future<void> decline(String personId) => _set(personId, FriendState.none);

  /// Unfriend. The conversation goes with it — keeping an orphaned thread
  /// around would let you message someone you just removed.
  Future<void> remove(String personId) async {
    await _set(personId, FriendState.none);
    await _ref.read(chatProvider.notifier).closeThread(threadIdFor(personId));
  }

  Future<void> reset() async {
    state = await _repo.save(state.copyWith(links: const <String, FriendLink>{}));
  }
}

final friendsProvider = StateNotifierProvider<FriendsNotifier, FriendsState>(
  (ref) => FriendsNotifier(ref.watch(friendsRepositoryProvider), ref),
);

/// Requests waiting on you — drives the badge on the social entry point.
final pendingRequestCountProvider = Provider<int>((ref) => ref.watch(friendsProvider).pendingCount);

/// Free-text search over the directory, for the Discover tab.
final personSearchProvider = Provider.family<List<Person>, String>((ref, query) {
  final needle = query.trim().toLowerCase();
  final people = ref.watch(friendsProvider).discoverable;
  if (needle.isEmpty) return people;
  return people
      .where(
        (p) => p.name.toLowerCase().contains(needle) || p.headline.toLowerCase().contains(needle),
      )
      .toList();
});
