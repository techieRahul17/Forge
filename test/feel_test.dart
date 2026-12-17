import 'package:flutter_test/flutter_test.dart';
import 'package:gymdiet/core/feedback/fx.dart';
import 'package:gymdiet/data/models/user_profile.dart';
import 'package:gymdiet/data/repositories/local_store.dart';
import 'package:gymdiet/services/avatar/athlete_portrait.dart';
import 'package:gymdiet/services/avatar/avatar_view.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('athlete portraits', () {
    test('every style has a unique id and round-trips through its dp id', () {
      final ids = AthleteLook.all.map((l) => l.id).toSet();
      expect(ids, hasLength(AthleteLook.all.length));
      for (final l in AthleteLook.all) {
        expect(AthleteLook.byDpId(l.dpId), same(l));
      }
      expect(AthleteLook.byDpId('ironCat'), isNull); // an old cartoon id
      expect(AthleteLook.byDpId(''), isNull);
    });

    test('the same seed always gives the same face, of the asked sex', () {
      expect(AthleteLook.forSeed(42), same(AthleteLook.forSeed(42)));
      for (var seed = 0; seed < 40; seed++) {
        expect(AthleteLook.forSeed(seed, sex: Sex.female).sex, Sex.female);
        expect(AthleteLook.forSeed(seed, sex: Sex.male).sex, Sex.male);
      }
    });

    test('a style takes the person\'s own skin, hair and beard', () {
      final spec = AvatarChip.specForSeed(2); // even seeds are male
      final look = AthleteLook.byDpId('athlete:warlord')!.tintedFor(spec);
      expect(look.skin, spec.skin);
      expect(look.hair, spec.hair);
      expect(look.beard, switch (spec.facialHair) {
        0 => Beard.none,
        1 => Beard.stubble,
        _ => Beard.full,
      });
      final her = AthleteLook.byDpId('athlete:valkyrie')!.tintedFor(spec);
      expect(her.beard, Beard.none);
    });

    test('every style paints without errors', () async {
      for (final l in AthleteLook.all) {
        final img = await renderAthlete(l, 64);
        expect(img.width, 64);
      }
    });
  });

  group('feedback settings', () {
    test('default on, remembered, and applied to Fx', () async {
      final store = await LocalStore.initForTests();
      final n = FxSettingsNotifier(store);
      expect(n.state.haptics && n.state.sounds, isTrue);
      await n.setSounds(false);
      await n.setHaptics(false);
      expect(Fx.sounds || Fx.haptics, isFalse);
      final again = FxSettingsNotifier(store);
      expect(again.state.sounds || again.state.haptics, isFalse);
      // Every moment is safe to call with feedback off or no audio set up.
      Fx.pr();
      Fx.restDone();
      Fx.error();
      await again.setHaptics(true);
      expect(Fx.haptics, isTrue);
    });
  });
}
