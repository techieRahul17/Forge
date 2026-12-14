import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymdiet/core/widgets/muscle_map.dart';
import 'package:gymdiet/data/models/exercise_guide.dart';
import 'package:gymdiet/data/seed/exercise_guide_seed.dart';
import 'package:gymdiet/data/seed/exercise_seed.dart';
import 'package:gymdiet/services/demo/exercise_demo.dart';

void main() {
  group('exercise guides', () {
    test('every library exercise has a guide', () {
      final missing = ExerciseSeed.all.where((e) => ExerciseGuideSeed.byId(e.id) == null);
      expect(missing.map((e) => e.id), isEmpty);
    });

    test('every guide is complete and points at a real demo', () {
      for (final g in ExerciseGuideSeed.all) {
        expect(ExerciseSeed.byId(g.exerciseId), isNotNull, reason: g.exerciseId);
        expect(ExerciseDemos.byId(g.demo), isNotNull, reason: '${g.exerciseId} → ${g.demo}');
        expect(g.primary, isNotEmpty, reason: g.exerciseId);
        expect(g.steps.length, greaterThanOrEqualTo(3), reason: g.exerciseId);
        expect(
          g.primary.toSet().intersection(g.secondary.toSet()),
          isEmpty,
          reason: '${g.exerciseId} lists a muscle as both primary and secondary',
        );
      }
    });
  });

  group('demos', () {
    test('every pose in every loop is finite', () {
      for (final entry in ExerciseDemos.all.entries) {
        for (var i = 0; i <= 40; i++) {
          final p = entry.value.poseAt(i / 40);
          for (final v in [p.torso, p.arm, p.forearm, p.thigh, p.shin, p.hipX, p.lift]) {
            expect(v.isFinite, isTrue, reason: '${entry.key} @ ${i / 40}');
          }
        }
      }
    });

    testWidgets('every demo paints without throwing', (tester) async {
      for (final id in ExerciseDemos.all.keys) {
        await tester.pumpWidget(
          MaterialApp(
            home: Center(
              child: SizedBox(width: 240, height: 180, child: ExerciseDemo(demoId: id)),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 700));
        expect(tester.takeException(), isNull, reason: id);
      }
      // Stop the repeating controller before the test ends.
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('muscle map paints every muscle', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Center(
            child: SizedBox(width: 300, height: 300, child: MuscleMap(primary: Muscle.values)),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });
}
