import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/providers/app_providers.dart';
import '../../../data/models/social.dart';
import '../../../data/repositories/social_repository.dart';
import '../../diet/providers/diet_provider.dart';
import '../../profile/providers/profile_provider.dart';
import '../../workout/providers/workout_provider.dart';

/// Arena rooms with the user's live totals folded in.
///
/// Scores are never entered by hand — [syncMyScores] pushes whatever the user
/// has actually logged into every room they're in, so the leaderboard cannot
/// drift from the training log.
class ArenaNotifier extends StateNotifier<List<Challenge>> {
  ArenaNotifier(this._repo) : super(_repo.loadChallenges());

  final SocialRepository _repo;

  Future<void> sync({
    required double volumeKg,
    required double calories,
    required int workouts,
    required int proteinDays,
    required int streak,
  }) async {
    state = await _repo.syncMyScores(
      volumeKg: volumeKg,
      calories: calories,
      workouts: workouts,
      proteinDays: proteinDays,
      streak: streak,
    );
  }

  Future<bool> join(String code, String myName) async {
    final before = state.length;
    state = await _repo.joinByCode(code, myName);
    return state.any(
          (c) =>
              c.joinCode.toUpperCase() == code.trim().toUpperCase() && c.members.any((m) => m.isMe),
        ) ||
        state.length != before;
  }

  Future<Challenge> create({
    required String title,
    required String description,
    required ChallengeMetric metric,
    required Duration length,
    required double goal,
    required String myName,
  }) async {
    final challenge = Challenge(
      id: const Uuid().v4(),
      title: title,
      description: description,
      metric: metric,
      startsAt: DateTime.now(),
      endsAt: DateTime.now().add(length),
      goal: goal,
      joinCode: _code(),
      accentIndex: state.length % 5,
      members: [ArenaMember(id: 'me', name: myName, score: 0, isMe: true)],
    );
    state = await _repo.createChallenge(challenge);
    return challenge;
  }

  Future<void> leave(String id) async {
    state = await _repo.leave(id);
  }

  static String _code() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final seed = DateTime.now().microsecondsSinceEpoch;
    return List.generate(6, (i) => chars[(seed >> (i * 5)) % chars.length]).join();
  }
}

final arenaProvider = StateNotifierProvider<ArenaNotifier, List<Challenge>>(
  (ref) => ArenaNotifier(ref.watch(socialRepositoryProvider)),
);

/// Watches the user's real numbers and pushes them into the arena whenever they
/// change. Read this once high in the widget tree (the shell does) and every
/// leaderboard below stays current.
final arenaSyncProvider = Provider<void>((ref) {
  final stats = ref.watch(lifetimeStatsProvider);
  final proteinDays = ref.watch(proteinHitDaysProvider);

  Future.microtask(
    () => ref
        .read(arenaProvider.notifier)
        .sync(
          volumeKg: stats.totalVolumeKg,
          calories: stats.totalCaloriesBurned,
          workouts: stats.totalWorkouts,
          proteinDays: proteinDays,
          streak: stats.currentStreak,
        ),
  );
});

/// The single room shown on the home screen — the one where the user is closest
/// to overtaking someone, because that is the one worth a nudge.
final featuredChallengeProvider = Provider<Challenge?>((ref) {
  final live = ref.watch(arenaProvider).where((c) => c.isLive).toList();
  if (live.isEmpty) return null;
  live.sort((a, b) => a.myRank.compareTo(b.myRank));
  return live.first;
});

final myNameProvider = Provider<String>((ref) => ref.watch(profileProvider)?.name ?? 'You');
