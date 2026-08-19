import '../models/rewards.dart';
import 'local_store.dart';

class RewardsRepository {
  RewardsRepository(this._store);
  final LocalStore _store;

  RewardsState load() {
    final map = _store.getMap(LocalStore.kRewards);
    return map == null ? const RewardsState() : RewardsState.fromJson(map);
  }

  Future<void> save(RewardsState state) =>
      _store.putMap(LocalStore.kRewards, state.toJson());
}
