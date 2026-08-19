import 'arena_tier.dart';

/// What a redeemed token buys you.
enum CheatKind { meal, day }

extension CheatKindX on CheatKind {
  String get label => switch (this) {
        CheatKind.meal => 'Cheat meal',
        CheatKind.day => 'Cheat day',
      };

  String get blurb => switch (this) {
        CheatKind.meal =>
          'One meal off the leash. Adds headroom to today without touching your protein target.',
        CheatKind.day =>
          'A full day off the leash. Targets relax for the whole day — protein still counts.',
      };

  /// Extra calories granted on the day the token is spent.
  double get bonusKcal => switch (this) {
        CheatKind.meal => 550,
        CheatKind.day => 0, // Day tokens scale the target instead — see below.
      };

  /// Multiplier applied to the day's calorie target.
  double get targetMultiplier => switch (this) {
        CheatKind.meal => 1.0,
        CheatKind.day => 1.40,
      };
}

/// A single earned reward. Tokens are never granted by hand — they are minted
/// by [RewardsState.grant] when an achievement unlocks or an arena promotion
/// lands, and they carry the reason so the wallet can show what paid for them.
class CheatToken {
  const CheatToken({
    required this.id,
    required this.kind,
    required this.reason,
    required this.earnedAt,
    this.usedOnDayKey,
  });

  final String id;
  final CheatKind kind;
  final String reason;
  final DateTime earnedAt;

  /// `yyyy-MM-dd` the token was spent on, or null while it is still in the
  /// wallet. Storing the day rather than a bool is what lets the diet screen
  /// apply the allowance retroactively when you page back through history.
  final String? usedOnDayKey;

  bool get used => usedOnDayKey != null;

  CheatToken spendOn(String dayKey) => CheatToken(
        id: id,
        kind: kind,
        reason: reason,
        earnedAt: earnedAt,
        usedOnDayKey: dayKey,
      );

  CheatToken refund() => CheatToken(
        id: id,
        kind: kind,
        reason: reason,
        earnedAt: earnedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.name,
        'reason': reason,
        'earnedAt': earnedAt.toIso8601String(),
        'usedOnDayKey': usedOnDayKey,
      };

  factory CheatToken.fromJson(Map<dynamic, dynamic> j) => CheatToken(
        id: j['id'] as String,
        kind: CheatKind.values.byName(j['kind'] as String),
        reason: j['reason'] as String? ?? '',
        earnedAt: DateTime.parse(j['earnedAt'] as String),
        usedOnDayKey: j['usedOnDayKey'] as String?,
      );
}

/// Everything the reward loop persists: which badges have fired, how high the
/// ladder has ever been, and the cheat wallet.
class RewardsState {
  const RewardsState({
    this.tokens = const [],
    this.unlockedAt = const {},
    this.bestArenaIndex = 0,
    this.acknowledged = const {},
  });

  final List<CheatToken> tokens;

  /// Achievement id -> when it fired. Presence here *is* "unlocked".
  final Map<String, DateTime> unlockedAt;

  /// Highest arena index ever reached, so a trophy dip does not re-pay a
  /// promotion the user has already been rewarded for.
  final int bestArenaIndex;

  /// Ids the user has already seen the celebration for.
  final Set<String> acknowledged;

  // ---- Wallet ----

  List<CheatToken> get available => tokens.where((t) => !t.used).toList();

  int countAvailable(CheatKind kind) =>
      tokens.where((t) => !t.used && t.kind == kind).length;

  int get meals => countAvailable(CheatKind.meal);
  int get days => countAvailable(CheatKind.day);

  List<CheatToken> spentOn(String dayKey) =>
      tokens.where((t) => t.usedOnDayKey == dayKey).toList();

  /// The strongest allowance active on [dayKey]. A cheat day outranks a meal,
  /// so spending both does not stack into something silly.
  CheatKind? activeOn(String dayKey) {
    final on = spentOn(dayKey);
    if (on.isEmpty) return null;
    return on.any((t) => t.kind == CheatKind.day) ? CheatKind.day : CheatKind.meal;
  }

  /// Extra calories unlocked on [dayKey] against a base [target].
  double bonusKcalOn(String dayKey, int target) {
    final on = spentOn(dayKey);
    if (on.isEmpty) return 0;
    if (on.any((t) => t.kind == CheatKind.day)) {
      return target * (CheatKind.day.targetMultiplier - 1);
    }
    // Multiple meals in one day each add their headroom.
    return on.where((t) => t.kind == CheatKind.meal).length * CheatKind.meal.bonusKcal;
  }

  bool isUnlocked(String achievementId) => unlockedAt.containsKey(achievementId);

  RewardsState copyWith({
    List<CheatToken>? tokens,
    Map<String, DateTime>? unlockedAt,
    int? bestArenaIndex,
    Set<String>? acknowledged,
  }) =>
      RewardsState(
        tokens: tokens ?? this.tokens,
        unlockedAt: unlockedAt ?? this.unlockedAt,
        bestArenaIndex: bestArenaIndex ?? this.bestArenaIndex,
        acknowledged: acknowledged ?? this.acknowledged,
      );

  Map<String, dynamic> toJson() => {
        'tokens': tokens.map((t) => t.toJson()).toList(),
        'unlockedAt': unlockedAt.map((k, v) => MapEntry(k, v.toIso8601String())),
        'bestArenaIndex': bestArenaIndex,
        'acknowledged': acknowledged.toList(),
      };

  factory RewardsState.fromJson(Map<dynamic, dynamic> j) => RewardsState(
        tokens: (j['tokens'] as List? ?? [])
            .map((t) => CheatToken.fromJson(t as Map))
            .toList(),
        unlockedAt: {
          for (final e in (j['unlockedAt'] as Map? ?? {}).entries)
            e.key as String: DateTime.parse(e.value as String),
        },
        bestArenaIndex: (j['bestArenaIndex'] as num?)?.toInt() ?? 0,
        acknowledged:
            ((j['acknowledged'] as List?) ?? const []).cast<String>().toSet(),
      );
}

/// A reward that has just been earned — surfaced once, as a celebration.
class RewardGrant {
  const RewardGrant({
    required this.title,
    required this.detail,
    required this.kind,
    required this.count,
    this.arena,
  });

  final String title;
  final String detail;
  final CheatKind kind;
  final int count;
  final ForgeArena? arena;
}
