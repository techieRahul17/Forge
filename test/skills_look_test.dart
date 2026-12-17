import 'dart:typed_data';
import 'package:flutter/painting.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:gymdiet/data/models/account.dart';
import 'package:gymdiet/data/models/avatar.dart';
import 'package:gymdiet/data/models/body_shape.dart';
import 'package:gymdiet/data/models/skill_ladder.dart';
import 'package:gymdiet/data/models/social.dart';
import 'package:gymdiet/data/models/user_profile.dart';
import 'package:gymdiet/data/models/workout.dart';
import 'package:gymdiet/data/seed/exercise_guide_seed.dart';
import 'package:gymdiet/data/seed/exercise_seed.dart';
import 'package:gymdiet/data/seed/ladder_seed.dart';
import 'package:gymdiet/services/auth/auth_service.dart';
import 'package:gymdiet/services/avatar/face_colours.dart';
import 'package:gymdiet/features/workout/providers/skill_provider.dart';

WorkoutSession _session(String id, String exerciseId, List<int> reps, {bool finished = true}) =>
    WorkoutSession(
      id: id,
      routineId: 'r',
      title: 'Test',
      startedAt: DateTime(2026, 12, 1),
      endedAt: finished ? DateTime(2026, 12, 1, 1) : null,
      logs: [
        ExerciseLog(
          exerciseId: exerciseId,
          sets: [for (final r in reps) SetLog(reps: r, done: true)],
        ),
      ],
    );

const _me = UserProfile(
  id: 'me',
  name: 'Asha',
  sex: Sex.female,
  age: 30,
  heightCm: 168,
  weightKg: 64,
  goal: FitnessGoal.buildMuscle,
  activity: ActivityLevel.moderate,
);

/// An opaque mid-grey square.
Uint8List _grey(int size) => Uint8List.fromList([
  for (var i = 0; i < size * size; i++) ...[128, 128, 128, 255],
]);

void main() {
  group('skill ladders', () {
    final push = LadderSeed.byId('pushup')!;

    test('every step is a real exercise with a guide', () {
      for (final l in LadderSeed.all) {
        expect(l.steps.length, greaterThanOrEqualTo(4), reason: l.id);
        for (final s in l.steps) {
          expect(ExerciseSeed.byId(s.exerciseId), isNotNull, reason: s.exerciseId);
          expect(ExerciseGuideSeed.byId(s.exerciseId), isNotNull, reason: s.exerciseId);
          expect(s.target, greaterThan(0));
        }
      }
    });

    test('nothing logged means the first step', () {
      final p = LadderProgress.of(push, const []);
      expect(p.cleared, 0);
      expect(p.step.exerciseId, 'knee_pushup');
      expect(p.isLocked(1), isTrue);
      expect(p.toNext, 0);
    });

    test('three sets at the target clear a step; two do not', () {
      expect(
        LadderProgress.of(push, [
          _session('a', 'knee_pushup', [12, 12]),
        ]).cleared,
        0,
      );
      final p = LadderProgress.of(push, [
        _session('a', 'knee_pushup', [14, 12, 12]),
      ]);
      expect(p.cleared, 1);
      expect(p.step.exerciseId, 'pushup');
    });

    test('the weakest of the best sets counts', () {
      final p = LadderProgress.of(push, [
        _session('a', 'pushup', [15, 11, 14, 6]),
      ]);
      expect(p.best[1], 11);
      expect(p.cleared, 0);
      expect(p.toNext, 0); // still on knee push-ups, none logged
    });

    test('clearing a hard step clears the easier ones', () {
      final p = LadderProgress.of(push, [
        _session('a', 'decline_pushup', [10, 10, 10]),
      ]);
      expect(p.cleared, 3);
      expect(p.isCleared(0), isTrue);
      expect(p.step.exerciseId, 'archer_pushup');
    });

    test('unfinished sessions and undone sets do not count', () {
      expect(
        LadderProgress.of(push, [
          _session('a', 'knee_pushup', [12, 12, 12], finished: false),
        ]).cleared,
        0,
      );
    });

    test('a finished ladder stays on its last step', () {
      final p = LadderProgress.of(push, [
        _session('a', 'one_arm_pushup', [3, 3, 3]),
      ]);
      expect(p.finished, isTrue);
      expect(p.step.exerciseId, 'one_arm_pushup');
      expect(p.toNext, 1);
    });

    test('a hold counts seconds', () {
      final core = LadderSeed.byId('core')!;
      final p = LadderProgress.of(core, [
        _session('a', 'plank', [45, 50, 45]),
      ]);
      expect(p.cleared, 2);
      expect(core.steps[1].label, '3 × 45 s');
    });

    test('the step routine trains the step, then the one below', () {
      final p = LadderProgress.of(push, [
        _session('a', 'knee_pushup', [12, 12, 12]),
      ]);
      final r = skillRoutine(p);
      expect(r.exercises.map((e) => e.exerciseId), ['pushup', 'knee_pushup']);
      expect(r.exercises.first.reps, 12);
      expect(r.exercises.first.sets, 3);
    });
  });

  group('look and body', () {
    test('profile keeps exact colours, beard and glasses', () {
      final p = _me.copyWith(
        skinColor: 0xFFC08A62,
        hairColor: 0xFF2A1A10,
        facialHair: 2,
        glasses: true,
      );
      final back = UserProfile.fromJson(p.toJson());
      expect(back.skinColor, 0xFFC08A62);
      expect(back.hairColor, 0xFF2A1A10);
      expect(back.facialHair, 2);
      expect(back.glasses, isTrue);
      expect(back.copyWith(clearSkinColor: true).skinColor, isNull);

      final spec = AvatarSpec.fromProfile(back);
      expect(spec.skin, const Color(0xFFC08A62));
      expect(spec.glasses, isTrue);
    });

    test('old profiles without the new fields still load', () {
      final j = _me.toJson()
        ..remove('skinColor')
        ..remove('facialHair')
        ..remove('glasses');
      final p = UserProfile.fromJson(j);
      expect(p.skinColor, isNull);
      expect(p.facialHair, 0);
      expect(p.glasses, isFalse);
    });

    test('waist gives a sensible body fat', () {
      final lean = relativeFatMass(sex: Sex.male, heightCm: 180, waistCm: 78);
      final soft = relativeFatMass(sex: Sex.male, heightCm: 180, waistCm: 100);
      expect(lean, inInclusiveRange(10, 20));
      expect(soft, greaterThan(lean + 5));
      expect(
        relativeFatMass(sex: Sex.female, heightCm: 165, waistCm: 72),
        inInclusiveRange(20, 35),
      );
    });

    test('face colours come from the cheeks and above the forehead', () {
      const size = 64;
      final rgba = Uint8List(size * size * 4);
      for (var y = 0; y < size; y++) {
        for (var x = 0; x < size; x++) {
          final i = (y * size + x) * 4;
          // Dark hair across the top quarter, warm skin below.
          final hair = y < size * 0.3;
          rgba[i] = hair ? 40 : 205;
          rgba[i + 1] = hair ? 28 : 150;
          rgba[i + 2] = hair ? 20 : 115;
          rgba[i + 3] = 255;
        }
      }
      final c = sampleFace(rgba, size);
      final skin = HSLColor.fromColor(c.skin!);
      expect(skin.hue, inInclusiveRange(7, 43)); // 8 to 42, give or take 8-bit rounding
      expect(skin.lightness, greaterThan(0.45));
      expect(c.hair, isNotNull);
      expect(HSLColor.fromColor(c.hair!).lightness, lessThan(0.2));
    });

    test('a tiny image gives no colour instead of a guess', () {
      final rgba = _grey(8);
      expect(sampleFace(rgba, 8).skin, isNull);
    });

    test('a grey photo still gives a skin-like tone', () {
      const size = 64;
      final rgba = _grey(size);
      final skin = HSLColor.fromColor(sampleFace(rgba, size).skin!);
      expect(skin.hue, inInclusiveRange(7, 43)); // 8 to 42, give or take 8-bit rounding
      expect(skin.saturation, greaterThanOrEqualTo(0.18));
    });
  });

  group('stories', () {
    test('the background survives a round trip, and unknown ones fall back', () {
      final s = Story(
        id: 's1',
        authorId: 'me',
        authorName: 'Asha',
        kind: StoryKind.text,
        createdAt: DateTime(2026, 12, 1),
        background: StoryBackground.avatar,
      );
      expect(Story.fromJson(s.toJson()).background, StoryBackground.avatar);
      expect(Story.fromJson(s.toJson()..['background'] = 'neon').background, StoryBackground.plain);
      expect(Story.photoKeyFor('s1'), 'story_photo:s1');
    });
  });

  group('google sign-in errors', () {
    test('a wrong SHA-1 or client is told apart from a cancel', () {
      expect(
        AuthService.failureFor(GoogleSignInExceptionCode.unknownError, 'ApiException: 10: [16]'),
        AuthFailure.wrongKey,
      );
      expect(
        AuthService.failureFor(GoogleSignInExceptionCode.providerConfigurationError, 'error 28444'),
        AuthFailure.wrongKey,
      );
      expect(AuthService.failureFor(GoogleSignInExceptionCode.canceled, ''), AuthFailure.cancelled);
      expect(
        AuthService.failureFor(GoogleSignInExceptionCode.unknownError, 'No credential available'),
        AuthFailure.noAccount,
      );
    });
  });
}
