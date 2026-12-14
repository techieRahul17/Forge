import '../models/friends.dart';
import '../seed/friends_seed.dart';
import 'local_store.dart';

/// The social graph.
///
/// Only the *links* are persisted — the directory itself comes from the seed,
/// because on a real backend it would come from a search endpoint rather than
/// living on the device. Storing edges but not nodes keeps that seam obvious.
class FriendsRepository {
  FriendsRepository(this._store);
  final LocalStore _store;

  FriendsState load() {
    final map = _store.getMap(LocalStore.kFriends);
    return FriendsState(
      directory: FriendsSeed.directory,
      links: map == null ? FriendsSeed.initialLinks() : FriendsState.linksFromJson(map),
    );
  }

  Future<FriendsState> save(FriendsState state) async {
    await _store.putMap(LocalStore.kFriends, state.toJson());
    return state;
  }

  /// Moves one person to [next] and persists.
  Future<FriendsState> setState(
    FriendsState current,
    String personId,
    FriendState next, {
    String message = '',
  }) {
    final links = Map<String, FriendLink>.from(current.links);
    if (next == FriendState.none) {
      links.remove(personId);
    } else {
      links[personId] =
          (links[personId] ?? FriendLink(personId: personId, state: next, at: DateTime.now())).to(
            next,
            message: message,
          );
    }
    return save(current.copyWith(links: links));
  }
}
