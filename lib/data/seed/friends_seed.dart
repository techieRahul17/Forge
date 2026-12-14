import '../models/friends.dart';

/// The local people directory.
///
/// Two of these (`arjun`, `meera`) match the seeded chat threads, so they start
/// as friends and their conversations are already there. Two more start with an
/// **incoming** request pending, so the accept/decline flow is reachable the
/// first time you open the app rather than needing a second device to test.
abstract final class FriendsSeed {
  static const directory = <Person>[
    Person(
      id: 'arjun',
      name: 'Arjun',
      headline: 'Powerlifter · chasing a 200 kg deadlift',
      avatarSeed: 2,
      trophies: 2140,
      streak: 12,
    ),
    Person(
      id: 'meera',
      name: 'Meera',
      headline: 'Hybrid athlete · runs before she lifts',
      avatarSeed: 5,
      trophies: 1880,
      streak: 21,
    ),
    Person(
      id: 'dev',
      name: 'Dev',
      headline: 'Cutting for a wedding in March',
      avatarSeed: 8,
      trophies: 940,
      streak: 4,
    ),
    Person(
      id: 'nisha',
      name: 'Nisha',
      headline: 'Calisthenics · first muscle-up last week',
      avatarSeed: 11,
      trophies: 1520,
      streak: 9,
    ),
    Person(
      id: 'kabir',
      name: 'Kabir',
      headline: 'Bulking loudly. Ask about oats.',
      avatarSeed: 14,
      trophies: 3110,
      streak: 33,
    ),
    Person(
      id: 'aisha',
      name: 'Aisha',
      headline: 'Marathon block · 60 km weeks',
      avatarSeed: 17,
      trophies: 2620,
      streak: 18,
    ),
    Person(
      id: 'rohan',
      name: 'Rohan',
      headline: 'Back after two years off. Be nice.',
      avatarSeed: 20,
      trophies: 380,
      streak: 2,
    ),
    Person(
      id: 'tara',
      name: 'Tara',
      headline: 'Yoga + kettlebells · mobility gremlin',
      avatarSeed: 23,
      trophies: 1290,
      streak: 15,
    ),
    Person(
      id: 'imran',
      name: 'Imran',
      headline: 'Night shifts, 5am sessions, no excuses',
      avatarSeed: 26,
      trophies: 4025,
      streak: 47,
    ),
    Person(
      id: 'sana',
      name: 'Sana',
      headline: 'Strongwoman training · loves a yoke walk',
      avatarSeed: 29,
      trophies: 3450,
      streak: 26,
    ),
    Person(
      id: 'vikram',
      name: 'Vikram',
      headline: 'Tracking every gram. Spreadsheet guy.',
      avatarSeed: 32,
      trophies: 1710,
      streak: 11,
    ),
    Person(
      id: 'leah',
      name: 'Leah',
      headline: 'Climber · pull day is every day',
      avatarSeed: 35,
      trophies: 2240,
      streak: 22,
    ),
  ];

  /// The graph a fresh install starts with.
  static Map<String, FriendLink> initialLinks() {
    final now = DateTime.now();
    FriendLink link(String id, FriendState state, Duration ago, [String msg = '']) =>
        FriendLink(personId: id, state: state, at: now.subtract(ago), message: msg);

    return {
      'arjun': link('arjun', FriendState.friends, const Duration(days: 40)),
      'meera': link('meera', FriendState.friends, const Duration(days: 26)),
      'kabir': link(
        'kabir',
        FriendState.incoming,
        const Duration(hours: 5),
        'Saw your volume on the Iron League board. Train together?',
      ),
      'nisha': link(
        'nisha',
        FriendState.incoming,
        const Duration(days: 1),
        'Hey! We are in the same arena — add me?',
      ),
    };
  }

  static Person? byId(String id) {
    for (final p in directory) {
      if (p.id == id) return p;
    }
    return null;
  }
}
