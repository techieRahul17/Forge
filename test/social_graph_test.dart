import 'package:flutter_test/flutter_test.dart';
import 'package:gymdiet/data/models/account.dart';
import 'package:gymdiet/data/models/arena_tier.dart';
import 'package:gymdiet/data/models/friends.dart';
import 'package:gymdiet/data/models/rewards.dart';
import 'package:gymdiet/data/seed/friends_seed.dart';

void main() {
  group('Friend graph', () {
    FriendsState seeded() => FriendsState(
          directory: FriendsSeed.directory,
          links: FriendsSeed.initialLinks(),
        );

    test('a fresh install has requests waiting, so the flow is reachable', () {
      final state = seeded();
      expect(state.incoming, isNotEmpty);
      expect(state.pendingCount, state.incoming.length);
    });

    test('buckets are mutually exclusive and cover the directory', () {
      final state = seeded();
      final total = state.friends.length +
          state.incoming.length +
          state.outgoing.length +
          state.discoverable.length;
      expect(total, state.directory.length);
    });

    test('unknown people default to no connection', () {
      expect(seeded().stateOf('nobody'), FriendState.none);
    });

    test('a link transition keeps the person and updates the timestamp', () {
      final before = FriendLink(
        personId: 'dev',
        state: FriendState.outgoing,
        at: DateTime(2020),
      );
      final after = before.to(FriendState.friends);
      expect(after.personId, 'dev');
      expect(after.state, FriendState.friends);
      expect(after.at.isAfter(before.at), isTrue);
    });

    test('links survive a JSON round-trip', () {
      final state = seeded();
      final restored = FriendsState.linksFromJson(state.toJson());
      expect(restored.length, state.links.length);
      expect(restored['kabir']!.state, FriendState.incoming);
      expect(restored['kabir']!.message, isNotEmpty);
    });

    test('seeded friends match a seeded chat thread', () {
      // 'arjun' and 'meera' have conversations in SocialSeed; if they were not
      // friends the threads would be orphaned.
      final state = seeded();
      expect(state.stateOf('arjun'), FriendState.friends);
      expect(state.stateOf('meera'), FriendState.friends);
    });

    test('directory ids are unique', () {
      final ids = FriendsSeed.directory.map((p) => p.id).toSet();
      expect(ids.length, FriendsSeed.directory.length);
    });
  });

  group('Account', () {
    test('guest accounts are local and flagged', () {
      final guest = ForgeAccount.guest();
      expect(guest.isGuest, isTrue);
      expect(guest.email, isEmpty);
      expect(guest.provider, AuthProvider.guest);
    });

    test('initials handle one, two and many names', () {
      expect(const ForgeAccount(id: '1', name: 'Rahul').initials, 'R');
      expect(const ForgeAccount(id: '1', name: 'Rahul V S').initials, 'RS');
      expect(const ForgeAccount(id: '1', name: '   ').initials, '?');
    });

    test('round-trips through JSON', () {
      final account = ForgeAccount(
        id: 'g1',
        name: 'Rahul',
        email: 'a@b.com',
        photoUrl: 'https://example.com/p.png',
        provider: AuthProvider.google,
        signedInAt: DateTime(2026, 8, 21),
      );
      final restored = ForgeAccount.fromJson(account.toJson());
      expect(restored.id, account.id);
      expect(restored.provider, AuthProvider.google);
      expect(restored.hasPhoto, isTrue);
    });
  });

  group('Cheat allowances', () {
    CheatToken token(CheatKind kind, {String? day}) => CheatToken(
          id: '${kind.name}-${day ?? 'unspent'}',
          kind: kind,
          reason: 'test',
          earnedAt: DateTime(2026),
          usedOnDayKey: day,
        );

    test('unspent tokens count toward the wallet', () {
      final state = RewardsState(tokens: [
        token(CheatKind.meal),
        token(CheatKind.meal),
        token(CheatKind.day),
      ]);
      expect(state.meals, 2);
      expect(state.days, 1);
    });

    test('spending removes a token from the wallet', () {
      final state = RewardsState(tokens: [token(CheatKind.meal, day: '2026-08-21')]);
      expect(state.meals, 0);
      expect(state.activeOn('2026-08-21'), CheatKind.meal);
    });

    test('a cheat day outranks a meal spent the same day', () {
      final state = RewardsState(tokens: [
        token(CheatKind.meal, day: '2026-08-21'),
        token(CheatKind.day, day: '2026-08-21'),
      ]);
      expect(state.activeOn('2026-08-21'), CheatKind.day);
      // Day scales the target rather than stacking with the meal's flat bonus.
      expect(state.bonusKcalOn('2026-08-21', 2000), closeTo(800, 0.01));
    });

    test('multiple meals in one day stack', () {
      final state = RewardsState(tokens: [
        CheatToken(
            id: 'a',
            kind: CheatKind.meal,
            reason: '',
            earnedAt: DateTime(2026),
            usedOnDayKey: '2026-08-21'),
        CheatToken(
            id: 'b',
            kind: CheatKind.meal,
            reason: '',
            earnedAt: DateTime(2026),
            usedOnDayKey: '2026-08-21'),
      ]);
      expect(state.bonusKcalOn('2026-08-21', 2000), closeTo(1100, 0.01));
    });

    test('other days are unaffected', () {
      final state = RewardsState(tokens: [token(CheatKind.day, day: '2026-08-21')]);
      expect(state.activeOn('2026-08-22'), isNull);
      expect(state.bonusKcalOn('2026-08-22', 2000), 0);
    });
  });

  group('Arena ladder', () {
    test('trophies map to the right arena', () {
      expect(ForgeArenaX.forTrophies(0), ForgeArena.rookieYard);
      expect(ForgeArenaX.forTrophies(399), ForgeArena.rookieYard);
      expect(ForgeArenaX.forTrophies(400), ForgeArena.ironAlley);
      expect(ForgeArenaX.forTrophies(999999), ForgeArena.olympus);
    });

    test('gates strictly increase', () {
      for (var i = 1; i < ForgeArena.values.length; i++) {
        expect(ForgeArena.values[i].gate,
            greaterThan(ForgeArena.values[i - 1].gate));
      }
    });

    test('progress is 0 at a gate and approaches 1 before the next', () {
      const at = LadderStanding(
        trophies: 400,
        arena: ForgeArena.ironAlley,
        best: ForgeArena.ironAlley,
      );
      expect(at.progress, 0);
      expect(at.toNext, ForgeArena.chalkPit.gate - 400);

      const near = LadderStanding(
        trophies: 899,
        arena: ForgeArena.ironAlley,
        best: ForgeArena.ironAlley,
      );
      expect(near.progress, greaterThan(0.99));
      expect(near.toNext, 1);
    });

    test('the top arena is complete and has nothing above it', () {
      const top = LadderStanding(
        trophies: 9000,
        arena: ForgeArena.olympus,
        best: ForgeArena.olympus,
      );
      expect(top.next, isNull);
      expect(top.progress, 1);
      expect(top.toNext, 0);
      expect(ForgeArena.olympus.isTop, isTrue);
    });
  });
}
