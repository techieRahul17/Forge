import 'dart:typed_data';

import '../../data/models/meal_scan.dart';
import 'ai_client.dart';
import 'anthropic_client.dart';

/// Reads a meal photo into foods and portions.
///
/// The model names each food and estimates how much is on the plate; the
/// numbers are then checked in [ScannedFood.fromModel], and the person
/// confirms or corrects every item before anything is logged.
class MealScanner {
  MealScanner(this._client);

  final AiClient _client;

  /// Photo reading needs the cloud model; the offline coach cannot see.
  bool get available => _client is AnthropicClient && _client.isConfigured;

  static const system = '''
You are a nutritionist estimating what is in a meal photo, for a calorie log.

For each distinct food or drink you can see:
- Name it specifically, the way the person would search for it: "chicken biryani", "dal tadka", "masala dosa", "2 fried eggs", "Greek yogurt with honey". Use the regional name for Indian and other cuisines.
- Estimate the weight in grams of the portion as served (cooked weight, edible part only). Judge size from what is in the frame: a dinner plate is about 26 cm across, a katori holds about 150 ml, a roti is about 15 cm and 35 to 45 g, a tablespoon is about 15 ml, a hand is about 18 cm long.
- Give calories, protein, carbohydrate and fat for that whole portion, not per 100 g, using standard food composition data (IFCT for Indian foods, USDA otherwise). Include the oil, ghee, butter, cream or sugar the dish is normally made with, and more if you can see it glistening or pooled.
- Write the portion the way a person would say it: "2 rotis", "1 katori", "1 cup", "half a plate".
- Set confidence: high when the food and the amount are both clear, medium when one is a judgement, low when you are guessing what it is or a lot is hidden.

Only list what you can see or what is plainly part of a dish you can see. Never add side dishes that are not in the photo. Group sauces and toppings with the dish they are on unless they are served separately. If the person's note says what something is or how much there is, believe the note.

If the photo has no food or drink in it, set is_food to false and return no items.

In note, say in one short sentence the thing most likely to make the estimate wrong, such as hidden oil or how deep a bowl is. Leave it empty if nothing stands out.''';

  Future<MealScan> scan(
    Uint8List image, {
    String mediaType = 'image/jpeg',
    String hint = '',
  }) async {
    final client = _client;
    if (client is! AnthropicClient || !client.isConfigured) {
      throw const AiException(AiFailure.auth, detail: 'Photo reading needs the cloud model.');
    }
    final note = hint.trim();
    final json = await client.structured(
      system: system,
      prompt: note.isEmpty
          ? 'What is in this meal, and how much?'
          : 'What is in this meal, and how much? My note: $note',
      schema: MealScan.schema,
      image: image,
      mediaType: mediaType,
      effort: AiEffort.medium,
    );
    return MealScan.fromModel(json);
  }
}
