import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/providers/app_providers.dart';
import '../../../data/models/social.dart';
import '../../../data/models/workout.dart';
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

  Future<void> sync(double Function(Challenge c) score) async {
    state = await _repo.syncMyScores(score);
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

/// Your score in a room: what you logged between its start and its end.
double roomScore(
  Challenge c,
  Iterable<WorkoutSession> sessions, {
  required int Function(DateTime from, DateTime to) proteinDays,
}) {
  final counted = sessions.where(
    (s) => s.isFinished && !s.startedAt.isBefore(c.startsAt) && s.startedAt.isBefore(c.endsAt),
  );
  double sum(double Function(WorkoutSession s) of) => counted.fold(0, (v, s) => v + of(s));
  return switch (c.metric) {
    ChallengeMetric.volumeKg => sum((s) => s.totalVolume),
    ChallengeMetric.calories => sum((s) => s.caloriesBurned),
    ChallengeMetric.workouts => counted.length.toDouble(),
    ChallengeMetric.distance => sum((s) => (s.activity?.distanceM ?? 0) / 1000),
    ChallengeMetric.protein => proteinDays(c.startsAt, c.endsAt).toDouble(),
    ChallengeMetric.steps => 0,
  };
}

/// Watches the user's real numbers and pushes them into the arena whenever they
/// change. Read this once high in the widget tree (the shell does) and every
/// leaderboard below stays current.
final arenaSyncProvider = Provider<void>((ref) {
  final sessions = ref.watch(sessionsProvider);
  final target = ref.watch(profileProvider.select((p) => p?.proteinTargetG)) ?? 0;
  // Changes whenever a meal does.
  ref.watch(proteinHitDaysProvider);
  final diet = ref.watch(dietRepositoryProvider);

  Future.microtask(
    () => ref
        .read(arenaProvider.notifier)
        .sync(
          (c) => roomScore(
            c,
            sessions,
            proteinDays: (from, to) =>
                target <= 0 ? 0 : diet.proteinHitDaysBetween(target.toDouble(), from, to),
          ),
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
