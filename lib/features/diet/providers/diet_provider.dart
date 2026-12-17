import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/utils/date_x.dart';
import '../../../data/models/nutrition.dart';
import '../../../data/models/progress.dart';
import '../../../data/models/rewards.dart';
import '../../../data/repositories/diet_repository.dart';
import '../../../services/ai/meal_scanner.dart';
import '../../profile/providers/profile_provider.dart';
import '../../rewards/providers/rewards_provider.dart';

/// Which day the diet tab is showing. Lets the user page back through history
/// without a second set of providers.
final selectedDayProvider = StateProvider<String>((ref) => Dates.today());

class DietNotifier extends StateNotifier<DietDay> {
  DietNotifier(this._repo, this._dayKey) : super(_repo.dayFor(_dayKey));

  final DietRepository _repo;
  final String _dayKey;

  Future<void> log(FoodItem food, MealSlot slot, double grams) async {
    state = await _repo.addEntry(
      _dayKey,
      MealEntry.fromFood(food, id: const Uuid().v4(), slot: slot, grams: grams),
    );
  }

  /// Logs a whole meal at once, as read from a photo.
  Future<void> logMeal(List<(FoodItem, double)> foods, MealSlot slot) async {
    for (final (food, grams) in foods) {
      state = await _repo.addEntry(
        _dayKey,
        MealEntry.fromFood(food, id: const Uuid().v4(), slot: slot, grams: grams),
      );
    }
  }

  Future<void> remove(String entryId) async {
    state = await _repo.removeEntry(_dayKey, entryId);
  }

  Future<void> addWater(int ml) async {
    state = await _repo.setWater(_dayKey, state.waterMl + ml);
  }

  Future<void> setWater(int ml) async {
    state = await _repo.setWater(_dayKey, ml);
  }

  void refresh() => state = _repo.dayFor(_dayKey);
}

/// The diet log for [selectedDayProvider].
final dietDayProvider = StateNotifierProvider<DietNotifier, DietDay>((ref) {
  final day = ref.watch(selectedDayProvider);
  return DietNotifier(ref.watch(dietRepositoryProvider), day);
});

/// Today specifically — the home screen needs it regardless of what day the
/// diet tab happens to be showing.
final todayDietProvider = Provider<DietDay>((ref) {
  final selected = ref.watch(selectedDayProvider);
  if (selected == Dates.today()) return ref.watch(dietDayProvider);
  return ref.watch(dietRepositoryProvider).today();
});

/// Everything the rings and bars need, in one computed object.
class MacroSummary {
  const MacroSummary({
    required this.kcal,
    required this.kcalTarget,
    required this.protein,
    required this.proteinTarget,
    required this.carbs,
    required this.carbsTarget,
    required this.fat,
    required this.fatTarget,
    required this.waterMl,
    required this.waterTargetMl,
    required this.burned,
    this.cheatKcal = 0,
    this.cheat,
  });

  final double kcal;
  final int kcalTarget;
  final double protein;
  final int proteinTarget;
  final double carbs;
  final int carbsTarget;
  final double fat;
  final int fatTarget;
  final int waterMl;
  final int waterTargetMl;

  /// Calories burned in training today — the diet ring's "earned back" number.
  final double burned;

  /// Headroom unlocked by a cheat token spent on this day.
  final double cheatKcal;

  /// Which allowance is running, if any.
  final CheatKind? cheat;

  /// The target the rings actually measure against, with any cheat allowance
  /// folded in. Everything user-facing should use this rather than the raw
  /// [kcalTarget] — a cheat day that still shows you 40% over is not a reward.
  int get effectiveKcalTarget => (kcalTarget + cheatKcal).round();

  /// Cheat calories arrive as carbs and fat. Protein stays where it was: the
  /// point of a cheat is the pizza, not skipping the chicken.
  int get effectiveCarbsTarget =>
      cheatKcal <= 0 ? carbsTarget : carbsTarget + (cheatKcal * 0.55 / 4).round();

  int get effectiveFatTarget =>
      cheatKcal <= 0 ? fatTarget : fatTarget + (cheatKcal * 0.45 / 9).round();

  double get kcalProgress => effectiveKcalTarget == 0 ? 0 : kcal / effectiveKcalTarget;
  double get proteinProgress => proteinTarget == 0 ? 0 : protein / proteinTarget;
  double get waterProgress => waterTargetMl == 0 ? 0 : waterMl / waterTargetMl;

  /// What is left before hitting the target, including today's training burn.
  double get kcalRemaining => effectiveKcalTarget + burned - kcal;
}

final macroSummaryProvider = Provider<MacroSummary?>((ref) {
  final profile = ref.watch(profileProvider);
  if (profile == null) return null;

  final day = ref.watch(dietDayProvider);
  final burned = ref.watch(_todaysBurnProvider).clamp(0.0, 5000.0).toDouble();

  // Cheat tokens are bound to the day they were spent on, so paging back
  // through history shows the allowance that was actually in force then.
  final rewards = ref.watch(rewardsProvider);
  final dayKey = ref.watch(selectedDayProvider);

  return MacroSummary(
    kcal: day.kcal,
    kcalTarget: profile.calorieTarget,
    protein: day.proteinG,
    proteinTarget: profile.proteinTargetG,
    carbs: day.carbsG,
    carbsTarget: profile.carbTargetG,
    fat: day.fatG,
    fatTarget: profile.fatTargetG,
    waterMl: day.waterMl,
    waterTargetMl: profile.waterTargetMl,
    burned: burned,
    cheatKcal: rewards.bonusKcalOn(dayKey, profile.calorieTarget),
    cheat: rewards.activeOn(dayKey),
  );
});

/// Kept private and lazily imported to avoid a hard dependency cycle between
/// the diet and workout feature providers.
final _todaysBurnProvider = Provider<double>((ref) {
  final sessions = ref.watch(_sessionsForBurnProvider);
  final today = Dates.today();
  return sessions.where((s) => s.dayKey == today).fold(0.0, (sum, s) => sum + s.calories);
});

/// Minimal projection of workout sessions so the diet feature does not import
/// the whole workout provider graph.
class _BurnEntry {
  const _BurnEntry(this.dayKey, this.calories);
  final String dayKey;
  final double calories;
}

final _sessionsForBurnProvider = Provider<List<_BurnEntry>>((ref) {
  final repo = ref.watch(workoutRepositoryProvider);
  return [
    for (final s in repo.loadSessions())
      if (s.isFinished) _BurnEntry(s.startedAt.dayKey, s.caloriesBurned),
  ];
});

// ---- Food library ----

final foodSearchProvider = Provider.family<List<FoodItem>, ({String query, String? category})>(
  (ref, args) => ref.watch(dietRepositoryProvider).searchFoods(args.query, category: args.category),
);

final foodCategoriesProvider = Provider<List<String>>(
  (ref) => ref.watch(dietRepositoryProvider).categories(),
);

final frequentFoodsProvider = Provider<List<FoodItem>>(
  (ref) => ref.watch(dietRepositoryProvider).frequentFoods(),
);

// ---- Series ----

final kcalSeriesProvider = Provider.family<List<ChartPoint>, int>(
  (ref, days) => ref.watch(dietRepositoryProvider).kcalSeries(days: days),
);

final proteinSeriesProvider = Provider.family<List<ChartPoint>, int>(
  (ref, days) => ref.watch(dietRepositoryProvider).proteinSeries(days: days),
);

/// Days in the trailing week where protein hit target — the arena's
/// `ChallengeMetric.protein` score.
final proteinHitDaysProvider = Provider<int>((ref) {
  final profile = ref.watch(profileProvider);
  if (profile == null) return 0;
  return ref.watch(dietRepositoryProvider).proteinHitDays(profile.proteinTargetG.toDouble());
});

/// Reads meal photos when the cloud model is set up.
final mealScannerProvider = Provider<MealScanner>(
  (ref) => MealScanner(ref.watch(aiClientProvider)),
);
