import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../../../data/models/home_workout.dart';
import '../../../data/repositories/local_store.dart';
import '../../../data/seed/home_workout_seed.dart';
import 'workout_provider.dart';

/// Which plan is being followed, and since when. Progress itself is never
/// stored: it is read from finished workouts, so the two cannot disagree.
typedef ActivePlan = ({HomePlan plan, DateTime startedAt});

class PlanNotifier extends StateNotifier<ActivePlan?> {
  PlanNotifier(this._store) : super(_load(_store));

  final LocalStore _store;

  static ActivePlan? _load(LocalStore store) {
    final j = store.getMap(LocalStore.kPlan);
    final plan = HomeWorkoutSeed.planById(j?['id'] as String?);
    final at = DateTime.tryParse(j?['at'] as String? ?? '');
    return plan == null || at == null ? null : (plan: plan, startedAt: at);
  }

  Future<void> start(HomePlan plan) async {
    state = (plan: plan, startedAt: DateTime.now());
    await _store.putMap(LocalStore.kPlan, {
      'id': plan.id,
      'at': state!.startedAt.toIso8601String(),
    });
  }

  Future<void> stop() async {
    state = null;
    await _store.delete(LocalStore.kPlan);
  }
}

final activePlanProvider = StateNotifierProvider<PlanNotifier, ActivePlan?>(
  (ref) => PlanNotifier(ref.watch(localStoreProvider)),
);

/// The plan in progress, the sessions finished, and the first one still to do.
typedef PlanStatus = ({HomePlan plan, Set<int> done, int next, bool finished});

final planStatusProvider = Provider<PlanStatus?>((ref) {
  final active = ref.watch(activePlanProvider);
  if (active == null) return null;
  final done = active.plan.done(ref.watch(sessionsProvider), active.startedAt);
  var next = 0;
  while (next < active.plan.total && done.contains(next)) {
    next++;
  }
  return (plan: active.plan, done: done, next: next, finished: next >= active.plan.total);
});
