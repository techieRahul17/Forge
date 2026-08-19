enum MealSlot { breakfast, lunch, snack, dinner }

extension MealSlotX on MealSlot {
  String get label => switch (this) {
        MealSlot.breakfast => 'Breakfast',
        MealSlot.lunch => 'Lunch',
        MealSlot.snack => 'Snacks',
        MealSlot.dinner => 'Dinner',
      };

  /// Share of the daily calorie target that usually lands in this slot.
  double get share => switch (this) {
        MealSlot.breakfast => 0.25,
        MealSlot.lunch => 0.35,
        MealSlot.snack => 0.10,
        MealSlot.dinner => 0.30,
      };
}

/// A food in the library. All macros are **per 100 g** so any serving size can
/// be derived; [servingG] is just the default portion offered in the UI.
class FoodItem {
  const FoodItem({
    required this.id,
    required this.name,
    required this.kcal,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    this.servingG = 100,
    this.servingLabel = '100 g',
    this.category = 'General',
    this.isVeg = true,
  });

  final String id;
  final String name;
  final double kcal;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final double servingG;
  final String servingLabel;
  final String category;
  final bool isVeg;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'kcal': kcal,
        'proteinG': proteinG,
        'carbsG': carbsG,
        'fatG': fatG,
        'servingG': servingG,
        'servingLabel': servingLabel,
        'category': category,
        'isVeg': isVeg,
      };

  factory FoodItem.fromJson(Map<dynamic, dynamic> j) => FoodItem(
        id: j['id'] as String,
        name: j['name'] as String,
        kcal: (j['kcal'] as num).toDouble(),
        proteinG: (j['proteinG'] as num).toDouble(),
        carbsG: (j['carbsG'] as num).toDouble(),
        fatG: (j['fatG'] as num).toDouble(),
        servingG: (j['servingG'] as num?)?.toDouble() ?? 100,
        servingLabel: j['servingLabel'] as String? ?? '100 g',
        category: j['category'] as String? ?? 'General',
        isVeg: j['isVeg'] as bool? ?? true,
      );
}

/// A food logged into a specific meal slot on a specific day.
class MealEntry {
  const MealEntry({
    required this.id,
    required this.foodId,
    required this.name,
    required this.slot,
    required this.grams,
    required this.kcalPer100,
    required this.proteinPer100,
    required this.carbsPer100,
    required this.fatPer100,
    required this.loggedAt,
  });

  final String id;
  final String foodId;
  final String name;
  final MealSlot slot;
  final double grams;
  final double kcalPer100;
  final double proteinPer100;
  final double carbsPer100;
  final double fatPer100;
  final DateTime loggedAt;

  double get _f => grams / 100;
  double get kcal => kcalPer100 * _f;
  double get proteinG => proteinPer100 * _f;
  double get carbsG => carbsPer100 * _f;
  double get fatG => fatPer100 * _f;

  factory MealEntry.fromFood(
    FoodItem food, {
    required String id,
    required MealSlot slot,
    required double grams,
    DateTime? at,
  }) =>
      MealEntry(
        id: id,
        foodId: food.id,
        name: food.name,
        slot: slot,
        grams: grams,
        kcalPer100: food.kcal,
        proteinPer100: food.proteinG,
        carbsPer100: food.carbsG,
        fatPer100: food.fatG,
        loggedAt: at ?? DateTime.now(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'foodId': foodId,
        'name': name,
        'slot': slot.name,
        'grams': grams,
        'kcalPer100': kcalPer100,
        'proteinPer100': proteinPer100,
        'carbsPer100': carbsPer100,
        'fatPer100': fatPer100,
        'loggedAt': loggedAt.toIso8601String(),
      };

  factory MealEntry.fromJson(Map<dynamic, dynamic> j) => MealEntry(
        id: j['id'] as String,
        foodId: j['foodId'] as String,
        name: j['name'] as String,
        slot: MealSlot.values.byName(j['slot'] as String),
        grams: (j['grams'] as num).toDouble(),
        kcalPer100: (j['kcalPer100'] as num).toDouble(),
        proteinPer100: (j['proteinPer100'] as num).toDouble(),
        carbsPer100: (j['carbsPer100'] as num).toDouble(),
        fatPer100: (j['fatPer100'] as num).toDouble(),
        loggedAt: DateTime.parse(j['loggedAt'] as String),
      );
}

/// Everything eaten and drunk on one calendar day.
class DietDay {
  const DietDay({required this.dayKey, this.entries = const [], this.waterMl = 0});

  /// `yyyy-MM-dd`, also the Hive key.
  final String dayKey;
  final List<MealEntry> entries;
  final int waterMl;

  double get kcal => entries.fold(0.0, (v, e) => v + e.kcal);
  double get proteinG => entries.fold(0.0, (v, e) => v + e.proteinG);
  double get carbsG => entries.fold(0.0, (v, e) => v + e.carbsG);
  double get fatG => entries.fold(0.0, (v, e) => v + e.fatG);

  List<MealEntry> forSlot(MealSlot slot) => entries.where((e) => e.slot == slot).toList();
  double kcalForSlot(MealSlot slot) =>
      forSlot(slot).fold(0.0, (v, e) => v + e.kcal);

  DietDay copyWith({List<MealEntry>? entries, int? waterMl}) =>
      DietDay(dayKey: dayKey, entries: entries ?? this.entries, waterMl: waterMl ?? this.waterMl);

  Map<String, dynamic> toJson() => {
        'dayKey': dayKey,
        'entries': entries.map((e) => e.toJson()).toList(),
        'waterMl': waterMl,
      };

  factory DietDay.fromJson(Map<dynamic, dynamic> j) => DietDay(
        dayKey: j['dayKey'] as String,
        entries: (j['entries'] as List).map((e) => MealEntry.fromJson(e as Map)).toList(),
        waterMl: (j['waterMl'] as num?)?.toInt() ?? 0,
      );
}
