import '../seed/food_seed.dart';
import 'nutrition.dart';

/// How sure the photo reading is about one food.
enum ScanConfidence { high, medium, low }

/// One food found in a meal photo, sized to the portion on the plate.
///
/// Values are kept per 100 g so changing [grams] rescales everything, the same
/// way a logged [MealEntry] works.
class ScannedFood {
  const ScannedFood({
    required this.name,
    required this.portion,
    required this.grams,
    required this.kcalPer100,
    required this.proteinPer100,
    required this.carbsPer100,
    required this.fatPer100,
    this.confidence = ScanConfidence.medium,
    this.matchedFoodId,
  });

  final String name;

  /// The portion in words, as a person would say it: "2 rotis", "1 katori".
  final String portion;
  final double grams;
  final double kcalPer100;
  final double proteinPer100;
  final double carbsPer100;
  final double fatPer100;
  final ScanConfidence confidence;

  /// Set when the values come from FORGE's own food list rather than the
  /// photo reading.
  final String? matchedFoodId;

  double get kcal => kcalPer100 * grams / 100;
  double get proteinG => proteinPer100 * grams / 100;
  double get carbsG => carbsPer100 * grams / 100;
  double get fatG => fatPer100 * grams / 100;

  ScannedFood withGrams(double g) => ScannedFood(
    name: name,
    portion: portion,
    grams: g.clamp(1, 2000).toDouble(),
    kcalPer100: kcalPer100,
    proteinPer100: proteinPer100,
    carbsPer100: carbsPer100,
    fatPer100: fatPer100,
    confidence: confidence,
    matchedFoodId: matchedFoodId,
  );

  /// A library food to log it as.
  FoodItem toFood(String id) => FoodItem(
    id: matchedFoodId ?? id,
    name: name,
    kcal: kcalPer100,
    proteinG: proteinPer100,
    carbsG: carbsPer100,
    fatG: fatPer100,
    servingG: grams,
    servingLabel: portion,
    category: 'Photo',
  );

  /// Reads one item of the model's answer and checks it.
  ///
  /// Two checks keep a confident-sounding guess honest:
  ///  * Calories must agree with the macros (4 kcal per gram of protein and
  ///    carbs, 9 per gram of fat). When they disagree by more than a quarter,
  ///    the macros win, since they are what the estimate is built from.
  ///  * A food that is clearly in FORGE's own list takes its measured values
  ///    per 100 g; the photo still decides how much is on the plate.
  static ScannedFood? fromModel(Map<String, dynamic> j) {
    double n(String k) {
      final v = (j[k] as num?)?.toDouble() ?? 0;
      return v.isFinite && v > 0 ? v : 0;
    }

    final name = (j['name'] as String? ?? '').trim();
    final grams = n('grams');
    if (name.isEmpty || grams <= 0) return null;
    final g = grams.clamp(1, 2000).toDouble();
    final protein = n('protein_g'), carbs = n('carbs_g'), fat = n('fat_g');
    var kcal = n('kcal');
    final fromMacros = protein * 4 + carbs * 4 + fat * 9;
    if (fromMacros > 0 && (kcal - fromMacros).abs() > fromMacros * 0.25) kcal = fromMacros;
    final confidence = ScanConfidence.values.asNameMap()[j['confidence']] ?? ScanConfidence.medium;
    final portion = (j['portion'] as String? ?? '').trim();

    final match = matchFood(name);
    if (match != null) {
      return ScannedFood(
        name: name,
        portion: portion.isEmpty ? '${g.round()} g' : portion,
        grams: g,
        kcalPer100: match.kcal,
        proteinPer100: match.proteinG,
        carbsPer100: match.carbsG,
        fatPer100: match.fatG,
        confidence: confidence,
        matchedFoodId: match.id,
      );
    }
    double per100(double v) => v / g * 100;
    return ScannedFood(
      name: name,
      portion: portion.isEmpty ? '${g.round()} g' : portion,
      grams: g,
      kcalPer100: per100(kcal),
      proteinPer100: per100(protein),
      carbsPer100: per100(carbs),
      fatPer100: per100(fat),
      confidence: confidence,
    );
  }

  /// Words that describe how a food is served rather than what it is.
  static const _filler = {
    'cooked',
    'raw',
    'plain',
    'whole',
    'fresh',
    'boiled',
    'homemade',
    'home',
    'made',
    'style',
    'with',
    'and',
    'of',
    'the',
    'a',
    'medium',
    'large',
    'small',
    'piece',
    'pieces',
  };

  static Set<String> _words(String s) => {
    for (final w in s.toLowerCase().split(RegExp(r'[^a-z]+')))
      if (w.length > 1 && !_filler.contains(w))
        w.endsWith('s') && w.length > 3 ? w.substring(0, w.length - 1) : w,
  };

  /// The library food [name] clearly is, or null. Every word of the library
  /// name must be in [name], so "fried rice" never takes white rice's numbers
  /// and "paneer tikka" never takes plain paneer's.
  static FoodItem? matchFood(String name) {
    final words = _words(name);
    if (words.isEmpty) return null;
    FoodItem? best;
    var bestSize = 0;
    for (final f in FoodSeed.all) {
      final need = _words(f.name.replaceAll(RegExp(r'\(.*?\)'), ''));
      if (need.isEmpty || !words.containsAll(need)) continue;
      // The scanned name may not add more than one word to the library's:
      // "dal" fits "yellow dal", not "dal makhani with butter cream".
      if (words.length - need.length > 1) continue;
      if (need.length > bestSize) {
        best = f;
        bestSize = need.length;
      }
    }
    return best;
  }
}

/// What a meal photo held.
class MealScan {
  const MealScan({required this.items, this.note = '', this.isFood = true});

  final List<ScannedFood> items;

  /// The biggest doubt about the estimate, in one sentence.
  final String note;
  final bool isFood;

  double get kcal => items.fold(0, (s, f) => s + f.kcal);
  double get proteinG => items.fold(0, (s, f) => s + f.proteinG);
  double get carbsG => items.fold(0, (s, f) => s + f.carbsG);
  double get fatG => items.fold(0, (s, f) => s + f.fatG);

  factory MealScan.fromModel(Map<String, dynamic> j) {
    final items = [
      for (final i in (j['items'] as List? ?? const []))
        if (i is Map<String, dynamic>) ?ScannedFood.fromModel(i),
    ];
    return MealScan(
      items: items.take(12).toList(),
      note: (j['note'] as String? ?? '').trim(),
      isFood: (j['is_food'] as bool? ?? true) && items.isNotEmpty,
    );
  }

  /// What the model must answer with.
  static const schema = <String, dynamic>{
    'type': 'object',
    'properties': {
      'is_food': {'type': 'boolean'},
      'items': {
        'type': 'array',
        'items': {
          'type': 'object',
          'properties': {
            'name': {'type': 'string'},
            'portion': {'type': 'string'},
            'grams': {'type': 'number'},
            'kcal': {'type': 'number'},
            'protein_g': {'type': 'number'},
            'carbs_g': {'type': 'number'},
            'fat_g': {'type': 'number'},
            'confidence': {
              'type': 'string',
              'enum': ['high', 'medium', 'low'],
            },
          },
          'required': [
            'name',
            'portion',
            'grams',
            'kcal',
            'protein_g',
            'carbs_g',
            'fat_g',
            'confidence',
          ],
          'additionalProperties': false,
        },
      },
      'note': {'type': 'string'},
    },
    'required': ['is_food', 'items', 'note'],
    'additionalProperties': false,
  };
}

/// Rounds for display: whole calories, grams to one decimal under 10.
String gramsLabel(double g) => g < 10 ? g.toStringAsFixed(1) : '${g.round()}';

/// Step size for nudging a portion: finer for small amounts.
double portionStep(double grams) => grams < 60 ? 5 : (grams < 250 ? 10 : 25);
