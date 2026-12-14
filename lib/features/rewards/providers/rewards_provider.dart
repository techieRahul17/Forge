import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/utils/date_x.dart';
import '../../../data/models/achievement.dart';
import '../../../data/models/arena_tier.dart';
import '../../../data/models/progress.dart';
import '../../../data/models/rewards.dart';
import '../../../data/models/workout.dart';
import '../../../data/repositories/rewards_repository.dart';
import '../../diet/providers/diet_provider.dart';
import '../../progress/providers/progress_provider.dart';
import '../../workout/providers/workout_provider.dart';

// ---------------------------------------------------------------- trophies

/// Lifetime personal-record count, kept out of [lifetimeStatsProvider] because
/// it needs a chronological replay the cheap aggregate does not do.
final lifetimePrCountProvider = Provider<int>((ref) {
  final repo = ref.watch(workoutRepositoryProvider);
  return repo.lifetimePrCount(ref.watch(sessionsProvider));
});

/// Volume in the trailing week — the avatar's "pump".
final recentVolumeProvider = Provider<double>((ref) {
  final repo = ref.watch(workoutRepositoryProvider);
  return repo.volumeSince(ref.watch(sessionsProvider), const Duration(days: 7));
});

/// Where every trophy came from.
///
/// Deliberately excludes achievements: badges are *awarded for* climbing, so
/// feeding them back into the trophy count would make the ladder self-fuelling
/// (and create a provider cycle).
final trophyBreakdownProvider = Provider<List<TrophySource>>(
  (ref) => trophySources(
    ref.watch(lifetimeStatsProvider),
    records: ref.watch(lifetimePrCountProvider),
    proteinDays: ref.watch(proteinHitDaysProvider),
  ),
);

/// The rules of the ladder, in one place.
List<TrophySource> trophySources(
  LifetimeStats s, {
  required int records,
  required int proteinDays,
}) => [
  TrophySource('Sessions', '18 each', s.totalWorkouts * 18, Icons.event_available_rounded),
  TrophySource('Personal records', '25 each', records * 25, Icons.trending_up_rounded),
  TrophySource(
    'Weight lifted',
    '4 per 1,000 kg',
    (s.totalVolumeKg / 1000).floor() * 4,
    Icons.fitness_center_rounded,
  ),
  TrophySource('Distance', '4 per km', s.totalDistanceKm.floor() * 4, Icons.directions_run_rounded),
  TrophySource(
    'Current streak',
    '6 per day',
    s.currentStreak * 6,
    Icons.local_fire_department_rounded,
  ),
  TrophySource('Best streak', '2 per day', s.longestStreak * 2, Icons.verified_rounded),
  TrophySource(
    'Protein, last seven days',
    '10 per day on target',
    proteinDays * 10,
    Icons.egg_alt_rounded,
  ),
];

/// What one session added: the ladder with it, minus the ladder without it.
final trophiesEarnedProvider = Provider.family<int, String>((ref, sessionId) {
  final repo = ref.watch(workoutRepositoryProvider);
  final all = ref.watch(sessionsProvider);
  int total(List<WorkoutSession> s) => trophySources(
    repo.lifetimeStats(s),
    records: repo.lifetimePrCount(s),
    proteinDays: 0,
  ).fold(0, (sum, x) => sum + x.points);
  return math.max(
    0,
    total(all) -
        total([
          for (final s in all)
            if (s.id != sessionId) s,
        ]),
  );
});

final trophiesProvider = Provider<int>(
  (ref) => ref.watch(trophyBreakdownProvider).fold(0, (sum, s) => sum + s.points),
);

final ladderStandingProvider = Provider<LadderStanding>((ref) {
  final trophies = ref.watch(trophiesProvider);
  final arena = ForgeArenaX.forTrophies(trophies);
  final bestIndex = ref.watch(rewardsProvider).bestArenaIndex;
  return LadderStanding(
    trophies: trophies,
    arena: arena,
    best: ForgeArena.values[bestIndex.clamp(0, ForgeArena.values.length - 1)],
  );
});

// ------------------------------------------------------------ achievements

/// Every badge with the user's live value for its metric folded in.
final achievementsProvider = Provider<List<AchieveProgress>>((ref) {
  final stats = ref.watch(lifetimeStatsProvider);
  final prs = ref.watch(lifetimePrCountProvider);
  final proteinDays = ref.watch(proteinHitDaysProvider);
  final weighIns = ref.watch(bodyLogsProvider).length;
  final routines = ref.watch(routinesProvider).length;
  final arenaIndex = ForgeArenaX.forTrophies(ref.watch(trophiesProvider)).index;
  final unlocked = ref.watch(rewardsProvider).unlockedAt;

  double value(AchieveMetric m) => switch (m) {
    AchieveMetric.workouts => stats.totalWorkouts.toDouble(),
    // Longest, not current: a badge you earned should not un-earn itself
    // the day you take a rest.
    AchieveMetric.streak => stats.longestStreak.toDouble(),
    AchieveMetric.volumeKg => stats.totalVolumeKg,
    AchieveMetric.caloriesBurned => stats.totalCaloriesBurned,
    AchieveMetric.sets => stats.totalSets.toDouble(),
    AchieveMetric.minutes => stats.totalMinutes.toDouble(),
    AchieveMetric.proteinDays => proteinDays.toDouble(),
    AchieveMetric.weighIns => weighIns.toDouble(),
    AchieveMetric.routines => routines.toDouble(),
    AchieveMetric.personalRecords => prs.toDouble(),
    AchieveMetric.arena => arenaIndex.toDouble(),
    AchieveMetric.distanceKm => stats.totalDistanceKm,
  };

  final list = [
    for (final a in Achievement.catalog)
      AchieveProgress(achievement: a, value: value(a.metric), unlockedAt: unlocked[a.id]),
  ];

  // Unlocked first (newest at the top), then whatever is closest to done —
  // the list should always open on something worth chasing.
  list.sort((a, b) {
    if (a.unlocked != b.unlocked) return a.unlocked ? -1 : 1;
    if (a.unlocked && b.unlocked) return b.unlockedAt!.compareTo(a.unlockedAt!);
    return b.fraction.compareTo(a.fraction);
  });
  return list;
});

final unlockedCountProvider = Provider<int>((ref) => ref.watch(rewardsProvider).unlockedAt.length);

// ----------------------------------------------------------------- wallet

class RewardsNotifier extends StateNotifier<RewardsState> {
  RewardsNotifier(this._repo, this._ref) : super(_repo.load());

  final RewardsRepository _repo;
  final Ref _ref;

  Future<void> _commit(RewardsState next) async {
    await _repo.save(next);
    state = next;
  }

  /// Mints tokens for anything newly earned.
  ///
  /// Idempotent by construction: achievements are keyed by id in [unlockedAt]
  /// and promotions are gated on [RewardsState.bestArenaIndex], so running this
  /// on every rebuild cannot double-pay.
  Future<void> sync({required List<AchieveProgress> achievements, required int arenaIndex}) async {
    final unlocked = Map<String, DateTime>.from(state.unlockedAt);
    final tokens = [...state.tokens];
    final grants = <RewardGrant>[];
    final now = DateTime.now();
    var changed = false;

    for (final p in achievements) {
      if (p.unlocked || p.fraction < 1) continue;
      final a = p.achievement;
      unlocked[a.id] = now;
      changed = true;
      for (var i = 0; i < a.tier.cheatMeals; i++) {
        tokens.add(
          CheatToken(id: const Uuid().v4(), kind: CheatKind.meal, reason: a.title, earnedAt: now),
        );
      }
      grants.add(
        RewardGrant(
          title: a.title,
          detail: a.description,
          kind: CheatKind.meal,
          count: a.tier.cheatMeals,
          badge: a,
        ),
      );
    }

    var best = state.bestArenaIndex;
    while (arenaIndex > best) {
      best++;
      final arena = ForgeArena.values[best];
      changed = true;
      for (var i = 0; i < arena.cheatDayReward; i++) {
        tokens.add(
          CheatToken(
            id: const Uuid().v4(),
            kind: CheatKind.day,
            reason: 'Promoted to ${arena.label}',
            earnedAt: now,
          ),
        );
      }
      grants.add(
        RewardGrant(
          title: arena.label,
          detail: arena.blurb,
          kind: CheatKind.day,
          count: arena.cheatDayReward,
          arena: arena,
        ),
      );
    }

    if (!changed) return;

    await _commit(state.copyWith(unlockedAt: unlocked, tokens: tokens, bestArenaIndex: best));

    if (grants.isNotEmpty) {
      _ref.read(pendingRewardsProvider.notifier).state = [
        ..._ref.read(pendingRewardsProvider),
        // The bigger news first: a new arena, then the badges.
        ...grants.where((g) => g.arena != null),
        ...grants.where((g) => g.arena == null),
      ];
    }
  }

  /// Spends one unused token of [kind] on [dayKey]. Returns false when the
  /// wallet is empty, so the UI can say so rather than silently doing nothing.
  Future<bool> spend(CheatKind kind, String dayKey) async {
    final index = state.tokens.indexWhere((t) => !t.used && t.kind == kind);
    if (index < 0) return false;
    final tokens = [...state.tokens];
    tokens[index] = tokens[index].spendOn(dayKey);
    await _commit(state.copyWith(tokens: tokens));
    return true;
  }

  /// Returns a token to the wallet — spending one on the wrong day should not
  /// be a punishment.
  Future<void> refund(String tokenId) async {
    final tokens = [for (final t in state.tokens) t.id == tokenId ? t.refund() : t];
    await _commit(state.copyWith(tokens: tokens));
  }

  Future<void> reset() => _commit(const RewardsState());
}

final rewardsProvider = StateNotifierProvider<RewardsNotifier, RewardsState>(
  (ref) => RewardsNotifier(ref.watch(rewardsRepositoryProvider), ref),
);

/// Celebrations waiting to be shown. The shell drains this.
final pendingRewardsProvider = StateProvider<List<RewardGrant>>((ref) => const []);

/// Watches the user's real numbers and mints anything newly earned. Read once
/// high in the tree (the shell does) and the whole reward loop stays live.
final rewardsSyncProvider = Provider<void>((ref) {
  final achievements = ref.watch(achievementsProvider);
  final arenaIndex = ForgeArenaX.forTrophies(ref.watch(trophiesProvider)).index;

  Future.microtask(
    () =>
        ref.read(rewardsProvider.notifier).sync(achievements: achievements, arenaIndex: arenaIndex),
  );
});

// ------------------------------------------------------------ cheat allowance

/// Extra calories unlocked on a given day by spent cheat tokens.
final cheatBonusProvider = Provider.family<double, ({String dayKey, int target})>(
  (ref, args) => ref.watch(rewardsProvider).bonusKcalOn(args.dayKey, args.target),
);

/// The allowance active today, for the home and diet headers.
final todaysCheatProvider = Provider<CheatKind?>(
  (ref) => ref.watch(rewardsProvider).activeOn(Dates.today()),
);
