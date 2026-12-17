import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymdiet/data/models/meal_scan.dart';
import 'package:gymdiet/data/seed/food_seed.dart';
import 'package:gymdiet/services/ai/ai_client.dart';
import 'package:gymdiet/services/ai/anthropic_client.dart';
import 'package:gymdiet/services/ai/meal_scanner.dart';
import 'package:gymdiet/services/ai/offline_coach.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Map<String, dynamic> _item(
  String name, {
  double grams = 200,
  double kcal = 300,
  double p = 10,
  double c = 40,
  double f = 11,
  String confidence = 'high',
}) => {
  'name': name,
  'portion': '1 plate',
  'grams': grams,
  'kcal': kcal,
  'protein_g': p,
  'carbs_g': c,
  'fat_g': f,
  'confidence': confidence,
};

void main() {
  group('reading the model', () {
    test('keeps an unknown dish as read and sizes it per 100 g', () {
      final f = ScannedFood.fromModel(
        _item('Hyderabadi haleem', grams: 250, kcal: 400, p: 25, c: 30, f: 20),
      )!;
      expect(f.matchedFoodId, isNull);
      expect(f.kcal, closeTo(400, 0.01));
      expect(f.kcalPer100, closeTo(160, 0.01));
      expect(f.withGrams(500).kcal, closeTo(800, 0.01));
    });

    test('calories that disagree with the macros give way to them', () {
      // 10*4 + 40*4 + 11*9 = 299, so 900 kcal is not believable.
      final f = ScannedFood.fromModel(_item('Mystery stew', kcal: 900))!;
      expect(f.kcal, closeTo(299, 0.01));
      // Within a quarter is left alone.
      expect(ScannedFood.fromModel(_item('Mystery stew', kcal: 330))!.kcal, closeTo(330, 0.01));
    });

    test('a food in the library takes its measured values', () {
      final f = ScannedFood.fromModel(_item('Dal tadka', grams: 150, kcal: 999, p: 1, c: 1, f: 1))!;
      final dal = FoodSeed.byId('dal_tadka')!;
      expect(f.matchedFoodId, 'dal_tadka');
      expect(f.kcal, closeTo(dal.kcal * 1.5, 0.01));
    });

    test('matching is strict about what the dish is', () {
      expect(ScannedFood.matchFood('2 rotis')?.id, 'roti');
      expect(ScannedFood.matchFood('Fried rice (veg)')?.id, 'veg_fried_rice');
      expect(ScannedFood.matchFood('Rice'), isNull); // which rice?
      expect(ScannedFood.matchFood('Paneer tikka masala with cream'), isNull);
      expect(ScannedFood.matchFood('Dal makhani')?.id, 'dal_makhani');
      expect(ScannedFood.matchFood('2 fried eggs')?.id, 'fried_egg');
    });

    test('nonsense items are dropped and portions are kept sane', () {
      final scan = MealScan.fromModel({
        'is_food': true,
        'note': 'Oil is hard to see.',
        'items': [
          _item('', grams: 100),
          _item('Toast', grams: 0),
          _item('Huge pot of rice', grams: 90000, kcal: 1, p: 0, c: 0, f: 0),
        ],
      });
      expect(scan.items, hasLength(1));
      expect(scan.items.single.grams, 2000);
      expect(scan.note, 'Oil is hard to see.');
    });

    test('a photo with no food says so', () {
      final scan = MealScan.fromModel({'is_food': false, 'note': '', 'items': <Object>[]});
      expect(scan.isFood, isFalse);
    });

    test('logged as a food with its own portion', () {
      final f = ScannedFood.fromModel(
        _item('Hyderabadi haleem', grams: 250, kcal: 400, p: 25, c: 30, f: 20),
      )!;
      final food = f.toFood('photo:1');
      expect(food.id, 'photo:1');
      expect(food.kcal, closeTo(160, 0.01));
      expect(food.servingG, 250);
    });
  });

  group('the request', () {
    final client = AnthropicClient(apiKey: 'test');

    test('sends the photo first and asks for JSON in the schema', () {
      final body = client.structuredBody(
        system: MealScanner.system,
        prompt: 'What is in this meal?',
        schema: MealScan.schema,
        image: Uint8List.fromList([1, 2, 3]),
      );
      final content = ((body['messages'] as List).single as Map)['content'] as List;
      expect((content.first as Map)['type'], 'image');
      expect(((content.first as Map)['source'] as Map)['data'], base64Encode([1, 2, 3]));
      expect((content.last as Map)['type'], 'text');
      final config = body['output_config'] as Map;
      expect((config['format'] as Map)['type'], 'json_schema');
      expect(config['effort'], 'medium');
      expect(body['thinking'], {'type': 'adaptive'});
    });

    test('reads the streamed JSON back', () async {
      final json = jsonEncode({
        'is_food': true,
        'note': '',
        'items': [_item('Masala dosa', grams: 150)],
      });
      String sse(Map<String, dynamic> e) => 'data: ${jsonEncode(e)}\n\n';
      final stream = [
        sse({
          'type': 'message_start',
          'message': {'usage': <String, int>{}},
        }),
        sse({
          'type': 'content_block_delta',
          'delta': {'type': 'text_delta', 'text': json.substring(0, 20)},
        }),
        sse({
          'type': 'content_block_delta',
          'delta': {'type': 'text_delta', 'text': json.substring(20)},
        }),
        sse({
          'type': 'message_delta',
          'delta': {'stop_reason': 'end_turn'},
          'usage': {'output_tokens': 9},
        }),
        sse({'type': 'message_stop'}),
      ].join();
      final c = AnthropicClient(
        apiKey: 'test',
        httpClient: MockClient.streaming(
          (_, _) async => http.StreamedResponse(Stream.value(utf8.encode(stream)), 200),
        ),
      );
      final scan = await MealScanner(c).scan(Uint8List(4));
      expect(scan.items.single.matchedFoodId, 'masala_dosa');
    });

    test('without the cloud model, photos are not offered', () {
      expect(MealScanner(OfflineCoach()).available, isFalse);
      expect(() => MealScanner(OfflineCoach()).scan(Uint8List(1)), throwsA(isA<AiException>()));
    });
  });
}
