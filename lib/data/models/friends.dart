/// Where you stand with another athlete.
enum FriendState {
  /// No connection at all — they show up in Discover.
  none,

  /// You asked, they have not answered.
  outgoing,

  /// They asked, it is on you to answer.
  incoming,

  /// Connected. A chat thread exists.
  friends,
}

extension FriendStateX on FriendState {
  String get label => switch (this) {
    FriendState.none => 'Add',
    FriendState.outgoing => 'Requested',
    FriendState.incoming => 'Respond',
    FriendState.friends => 'Friends',
  };
}

/// Someone you can train alongside.
///
/// The directory is seeded locally today. When a backend lands, only
/// `FriendsRepository` changes — everything above it already treats people as
/// opaque records fetched from somewhere.
class Person {
  const Person({
    required this.id,
    required this.name,
    this.headline = '',
    this.avatarSeed = 0,
    this.trophies = 0,
    this.streak = 0,
  });

  final String id;
  final String name;

  /// One line of "who they are" — shown under the name in Discover.
  final String headline;

  final int avatarSeed;
  final int trophies;
  final int streak;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'headline': headline,
    'avatarSeed': avatarSeed,
    'trophies': trophies,
    'streak': streak,
  };

  factory Person.fromJson(Map<dynamic, dynamic> j) => Person(
    id: j['id'] as String,
    name: j['name'] as String,
    headline: j['headline'] as String? ?? '',
    avatarSeed: (j['avatarSeed'] as num?)?.toInt() ?? 0,
    trophies: (j['trophies'] as num?)?.toInt() ?? 0,
    streak: (j['streak'] as num?)?.toInt() ?? 0,
  );
}

/// The edge between you and one [Person].
class FriendLink {
  const FriendLink({
    required this.personId,
    required this.state,
    required this.at,
    this.message = '',
  });

  final String personId;
  final FriendState state;
  final DateTime at;

  /// Optional note attached to a request.
  final String message;

  FriendLink to(FriendState next, {String? message}) => FriendLink(
    personId: personId,
    state: next,
    at: DateTime.now(),
    message: message ?? this.message,
  );

  Map<String, dynamic> toJson() => {
    'personId': personId,
    'state': state.name,
    'at': at.toIso8601String(),
    'message': message,
  };

  factory FriendLink.fromJson(Map<dynamic, dynamic> j) => FriendLink(
    personId: j['personId'] as String,
    state: FriendState.values.byName(j['state'] as String),
    at: DateTime.parse(j['at'] as String),
    message: j['message'] as String? ?? '',
  );
}

/// The whole social graph as this device knows it.
class FriendsState {
  const FriendsState({this.directory = const [], this.links = const {}});

  final List<Person> directory;

  /// personId -> link. Absence means [FriendState.none].
  final Map<String, FriendLink> links;

  FriendState stateOf(String personId) => links[personId]?.state ?? FriendState.none;

  Person? person(String id) {
    for (final p in directory) {
      if (p.id == id) return p;
    }
    return null;
  }

  List<Person> _where(FriendState state) => [
    for (final p in directory)
      if (stateOf(p.id) == state) p,
  ];

  List<Person> get friends => _where(FriendState.friends);
  List<Person> get incoming => _where(FriendState.incoming);
  List<Person> get outgoing => _where(FriendState.outgoing);

  /// Everyone you have no connection with — the Discover list.
  List<Person> get discoverable => _where(FriendState.none);

  /// Badge count for the nav: only requests that need *your* action.
  int get pendingCount => incoming.length;

  FriendsState copyWith({List<Person>? directory, Map<String, FriendLink>? links}) =>
      FriendsState(directory: directory ?? this.directory, links: links ?? this.links);

  Map<String, dynamic> toJson() => {'links': links.values.map((l) => l.toJson()).toList()};

  static Map<String, FriendLink> linksFromJson(Map<dynamic, dynamic> j) {
    final list = (j['links'] as List? ?? []).map((l) => FriendLink.fromJson(l as Map));
    return {for (final l in list) l.personId: l};
  }
}
