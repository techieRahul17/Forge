import '../models/nutrition.dart';

/// Starter food database, macros per 100 g. Indian staples are included first
/// because they are what most users log on day one.
///
/// Swap for a remote/OFF (Open Food Facts) lookup inside `DietRepository` when
/// you are ready — the UI only talks to the repository.
abstract final class FoodSeed {
  static const all = <FoodItem>[
    // ---- Indian staples ----
    FoodItem(id: 'roti', name: 'Roti (whole wheat)', kcal: 297, proteinG: 11, carbsG: 58, fatG: 3.7, servingG: 40, servingLabel: '1 roti (40 g)', category: 'Grains'),
    FoodItem(id: 'rice_cooked', name: 'White Rice (cooked)', kcal: 130, proteinG: 2.7, carbsG: 28, fatG: 0.3, servingG: 150, servingLabel: '1 cup (150 g)', category: 'Grains'),
    FoodItem(id: 'brown_rice', name: 'Brown Rice (cooked)', kcal: 123, proteinG: 2.7, carbsG: 26, fatG: 1.0, servingG: 150, servingLabel: '1 cup (150 g)', category: 'Grains'),
    FoodItem(id: 'dal', name: 'Dal (cooked toor)', kcal: 116, proteinG: 7.6, carbsG: 20, fatG: 0.4, servingG: 200, servingLabel: '1 bowl (200 g)', category: 'Legumes'),
    FoodItem(id: 'rajma', name: 'Rajma (cooked)', kcal: 127, proteinG: 8.7, carbsG: 22.8, fatG: 0.5, servingG: 200, servingLabel: '1 bowl (200 g)', category: 'Legumes'),
    FoodItem(id: 'chole', name: 'Chana / Chickpeas (cooked)', kcal: 164, proteinG: 8.9, carbsG: 27.4, fatG: 2.6, servingG: 150, servingLabel: '1 bowl (150 g)', category: 'Legumes'),
    FoodItem(id: 'idli', name: 'Idli', kcal: 158, proteinG: 4.5, carbsG: 32, fatG: 0.6, servingG: 60, servingLabel: '1 idli (60 g)', category: 'Breakfast'),
    FoodItem(id: 'dosa', name: 'Plain Dosa', kcal: 168, proteinG: 3.9, carbsG: 29, fatG: 3.7, servingG: 80, servingLabel: '1 dosa (80 g)', category: 'Breakfast'),
    FoodItem(id: 'poha', name: 'Poha', kcal: 130, proteinG: 2.6, carbsG: 27, fatG: 1.6, servingG: 180, servingLabel: '1 plate (180 g)', category: 'Breakfast'),
    FoodItem(id: 'upma', name: 'Upma', kcal: 143, proteinG: 3.4, carbsG: 22, fatG: 4.6, servingG: 180, servingLabel: '1 plate (180 g)', category: 'Breakfast'),
    FoodItem(id: 'paneer', name: 'Paneer', kcal: 265, proteinG: 18.3, carbsG: 1.2, fatG: 20.8, servingG: 100, servingLabel: '100 g', category: 'Protein'),
    FoodItem(id: 'curd', name: 'Curd / Dahi', kcal: 61, proteinG: 3.5, carbsG: 4.7, fatG: 3.3, servingG: 150, servingLabel: '1 cup (150 g)', category: 'Dairy'),
    FoodItem(id: 'sambar', name: 'Sambar', kcal: 85, proteinG: 3.5, carbsG: 12, fatG: 2.4, servingG: 150, servingLabel: '1 bowl (150 g)', category: 'Curry'),

    // ---- Protein ----
    FoodItem(id: 'chicken_breast', name: 'Chicken Breast (cooked)', kcal: 165, proteinG: 31, carbsG: 0, fatG: 3.6, servingG: 150, servingLabel: '150 g', category: 'Protein', isVeg: false),
    FoodItem(id: 'egg_whole', name: 'Whole Egg', kcal: 155, proteinG: 13, carbsG: 1.1, fatG: 11, servingG: 50, servingLabel: '1 egg (50 g)', category: 'Protein', isVeg: false),
    FoodItem(id: 'egg_white', name: 'Egg White', kcal: 52, proteinG: 11, carbsG: 0.7, fatG: 0.2, servingG: 33, servingLabel: '1 white (33 g)', category: 'Protein', isVeg: false),
    FoodItem(id: 'fish_rohu', name: 'Fish (Rohu, cooked)', kcal: 97, proteinG: 16.6, carbsG: 0, fatG: 1.4, servingG: 150, servingLabel: '150 g', category: 'Protein', isVeg: false),
    FoodItem(id: 'whey', name: 'Whey Protein Scoop', kcal: 400, proteinG: 80, carbsG: 7, fatG: 5, servingG: 30, servingLabel: '1 scoop (30 g)', category: 'Supplement'),
    FoodItem(id: 'soya_chunks', name: 'Soya Chunks (dry)', kcal: 345, proteinG: 52, carbsG: 33, fatG: 0.5, servingG: 50, servingLabel: '50 g dry', category: 'Protein'),
    FoodItem(id: 'tofu', name: 'Tofu', kcal: 76, proteinG: 8, carbsG: 1.9, fatG: 4.8, servingG: 150, servingLabel: '150 g', category: 'Protein'),

    // ---- Fruits & veg ----
    FoodItem(id: 'banana', name: 'Banana', kcal: 89, proteinG: 1.1, carbsG: 22.8, fatG: 0.3, servingG: 120, servingLabel: '1 medium (120 g)', category: 'Fruit'),
    FoodItem(id: 'apple', name: 'Apple', kcal: 52, proteinG: 0.3, carbsG: 13.8, fatG: 0.2, servingG: 180, servingLabel: '1 medium (180 g)', category: 'Fruit'),
    FoodItem(id: 'papaya', name: 'Papaya', kcal: 43, proteinG: 0.5, carbsG: 10.8, fatG: 0.3, servingG: 150, servingLabel: '1 bowl (150 g)', category: 'Fruit'),
    FoodItem(id: 'spinach', name: 'Spinach (cooked)', kcal: 23, proteinG: 2.9, carbsG: 3.6, fatG: 0.4, servingG: 100, servingLabel: '100 g', category: 'Vegetable'),
    FoodItem(id: 'broccoli', name: 'Broccoli', kcal: 34, proteinG: 2.8, carbsG: 6.6, fatG: 0.4, servingG: 100, servingLabel: '100 g', category: 'Vegetable'),
    FoodItem(id: 'salad', name: 'Mixed Salad', kcal: 25, proteinG: 1.2, carbsG: 4.5, fatG: 0.3, servingG: 150, servingLabel: '1 bowl (150 g)', category: 'Vegetable'),

    // ---- Fats, dairy, misc ----
    FoodItem(id: 'milk', name: 'Milk (toned)', kcal: 58, proteinG: 3.2, carbsG: 4.7, fatG: 3.0, servingG: 200, servingLabel: '1 glass (200 ml)', category: 'Dairy'),
    FoodItem(id: 'almonds', name: 'Almonds', kcal: 579, proteinG: 21, carbsG: 22, fatG: 50, servingG: 20, servingLabel: '15 nuts (20 g)', category: 'Nuts'),
    FoodItem(id: 'peanut_butter', name: 'Peanut Butter', kcal: 588, proteinG: 25, carbsG: 20, fatG: 50, servingG: 20, servingLabel: '1 tbsp (20 g)', category: 'Nuts'),
    FoodItem(id: 'ghee', name: 'Ghee', kcal: 900, proteinG: 0, carbsG: 0, fatG: 100, servingG: 10, servingLabel: '1 tsp (10 g)', category: 'Fats'),
    FoodItem(id: 'olive_oil', name: 'Olive Oil', kcal: 884, proteinG: 0, carbsG: 0, fatG: 100, servingG: 10, servingLabel: '1 tsp (10 g)', category: 'Fats'),
    FoodItem(id: 'oats', name: 'Oats (dry)', kcal: 389, proteinG: 16.9, carbsG: 66, fatG: 6.9, servingG: 50, servingLabel: '50 g dry', category: 'Grains'),
    FoodItem(id: 'bread_brown', name: 'Brown Bread', kcal: 247, proteinG: 13, carbsG: 41, fatG: 3.4, servingG: 30, servingLabel: '1 slice (30 g)', category: 'Grains'),
    FoodItem(id: 'sweet_potato', name: 'Sweet Potato (boiled)', kcal: 76, proteinG: 1.4, carbsG: 17.7, fatG: 0.1, servingG: 150, servingLabel: '150 g', category: 'Vegetable'),

    // ---- Treats (logged honestly) ----
    FoodItem(id: 'samosa', name: 'Samosa', kcal: 308, proteinG: 5, carbsG: 32, fatG: 18, servingG: 60, servingLabel: '1 piece (60 g)', category: 'Snack'),
    FoodItem(id: 'biryani_chicken', name: 'Chicken Biryani', kcal: 190, proteinG: 9, carbsG: 22, fatG: 7.5, servingG: 300, servingLabel: '1 plate (300 g)', category: 'Meal', isVeg: false),
    FoodItem(id: 'gulab_jamun', name: 'Gulab Jamun', kcal: 320, proteinG: 4, carbsG: 47, fatG: 13, servingG: 45, servingLabel: '1 piece (45 g)', category: 'Dessert'),
    FoodItem(id: 'cola', name: 'Cola', kcal: 42, proteinG: 0, carbsG: 10.6, fatG: 0, servingG: 330, servingLabel: '1 can (330 ml)', category: 'Beverage'),
    FoodItem(id: 'black_coffee', name: 'Black Coffee', kcal: 2, proteinG: 0.1, carbsG: 0, fatG: 0, servingG: 240, servingLabel: '1 cup (240 ml)', category: 'Beverage'),
  ];

  static FoodItem? byId(String id) => all.where((f) => f.id == id).firstOrNull;

  static List<FoodItem> search(String q) {
    final needle = q.trim().toLowerCase();
    if (needle.isEmpty) return all;
    return all
        .where((f) =>
            f.name.toLowerCase().contains(needle) || f.category.toLowerCase().contains(needle))
        .toList();
  }
}
