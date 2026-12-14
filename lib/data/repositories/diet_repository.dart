import '../../core/utils/date_x.dart';
import '../models/nutrition.dart';
import '../models/progress.dart';
import '../seed/food_seed.dart';
import 'local_store.dart';

class DietRepository {
  DietRepository(this._store);
  final LocalStore _store;

  // ---- Food library ----

  List<FoodItem> allFoods() => FoodSeed.all;

  FoodItem? food(String id) => FoodSeed.byId(id);

  List<FoodItem> searchFoods(String query, {String? category}) {
    final results = FoodSeed.search(query);
    if (category == null || category == 'All') return results;
    return results.where((f) => f.category == category).toList();
  }

  List<String> categories() {
    final set = FoodSeed.all.map((f) => f.category).toSet().toList()..sort();
    return ['All', ...set];
  }

  /// Foods the user logs most often, newest-weighted — powers "Quick add".
  List<FoodItem> frequentFoods({int limit = 8}) {
    final counts = <String, int>{};
    for (final day in _allDays()) {
      for (final e in day.entries) {
        counts.update(e.foodId, (v) => v + 1, ifAbsent: () => 1);
      }
    }
    final ranked = counts.keys.toList()..sort((a, b) => (counts[b] ?? 0).compareTo(counts[a] ?? 0));
    final out = <FoodItem>[];
    for (final id in ranked) {
      final f = food(id);
      if (f != null) out.add(f);
      if (out.length >= limit) break;
    }
    if (out.length < limit) {
      for (final f in FoodSeed.all) {
        if (out.length >= limit) break;
        if (!out.any((o) => o.id == f.id)) out.add(f);
      }
    }
    return out;
  }

  // ---- Daily logs ----

  Map<String, DietDay> _dayMap() {
    final raw = _store.getList(LocalStore.kDietDays);
    return {for (final m in raw) m['dayKey'] as String: DietDay.fromJson(m)};
  }

  List<DietDay> _allDays() => _dayMap().values.toList();

  DietDay dayFor(String dayKey) => _dayMap()[dayKey] ?? DietDay(dayKey: dayKey);

  DietDay today() => dayFor(Dates.today());

  Future<void> saveDay(DietDay day) async {
    final map = _dayMap()..[day.dayKey] = day;
    final list = map.values.map((d) => d.toJson()).toList()
      ..sort((a, b) => (a['dayKey'] as String).compareTo(b['dayKey'] as String));
    await _store.putList(LocalStore.kDietDays, list);
  }

  Future<DietDay> addEntry(String dayKey, MealEntry entry) async {
    final day = dayFor(dayKey);
    final updated = day.copyWith(entries: [...day.entries, entry]);
    await saveDay(updated);
    return updated;
  }

  Future<DietDay> removeEntry(String dayKey, String entryId) async {
    final day = dayFor(dayKey);
    final updated = day.copyWith(entries: day.entries.where((e) => e.id != entryId).toList());
    await saveDay(updated);
    return updated;
  }

  Future<DietDay> setWater(String dayKey, int ml) async {
    final day = dayFor(dayKey);
    final updated = day.copyWith(waterMl: ml.clamp(0, 20000));
    await saveDay(updated);
    return updated;
  }

  // ---- Series for charts ----

  List<ChartPoint> kcalSeries({int days = 14}) {
    final map = _dayMap();
    final range = Dates.lastNDays(days);
    return [
      for (var i = 0; i < range.length; i++)
        ChartPoint(
          i.toDouble(),
          map[range[i].dayKey]?.kcal ?? 0,
          label: Dates.weekdayShort(range[i].weekday),
        ),
    ];
  }

  List<ChartPoint> proteinSeries({int days = 14}) {
    final map = _dayMap();
    final range = Dates.lastNDays(days);
    return [
      for (var i = 0; i < range.length; i++)
        ChartPoint(
          i.toDouble(),
          map[range[i].dayKey]?.proteinG ?? 0,
          label: Dates.weekdayShort(range[i].weekday),
        ),
    ];
  }

  /// Average calories over the trailing [days] days that actually have logs.
  double averageKcal({int days = 7}) {
    final map = _dayMap();
    final logged = Dates.lastNDays(
      days,
    ).map((d) => map[d.dayKey]).whereType<DietDay>().where((d) => d.entries.isNotEmpty).toList();
    if (logged.isEmpty) return 0;
    return logged.fold(0.0, (v, d) => v + d.kcal) / logged.length;
  }

  /// Days from [from] to [to], both included, that hit at least [target] protein.
  int proteinHitDaysBetween(double target, DateTime from, DateTime to) {
    final a = from.dayKey, b = to.dayKey;
    return _dayMap().entries
        .where((e) => e.key.compareTo(a) >= 0 && e.key.compareTo(b) <= 0)
        .where((e) => e.value.proteinG >= target)
        .length;
  }

  /// Number of days in the trailing window that hit at least [target] protein.
  int proteinHitDays(double target, {int days = 7}) {
    final map = _dayMap();
    return Dates.lastNDays(
      days,
    ).map((d) => map[d.dayKey]).whereType<DietDay>().where((d) => d.proteinG >= target).length;
  }
}
