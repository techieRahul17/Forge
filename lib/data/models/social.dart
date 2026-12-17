/// Arena, stories and private messaging models.
///
/// These are backend-agnostic on purpose: the repositories currently serve them
/// from Hive + seed data, and swapping in Firebase/Supabase means changing only
/// the repository, not the UI.
library;

import '../../core/utils/formatters.dart';

enum ChallengeMetric {
  volumeKg,
  calories,
  workouts,
  steps,
  protein,
  distance;

  /// What a new room can be scored on. Steps stay readable in old rooms, but
  /// FORGE does not count them, so nobody could ever score.
  static const playable = [workouts, distance, volumeKg, calories, protein];
}

extension ChallengeMetricX on ChallengeMetric {
  String get label => switch (this) {
    ChallengeMetric.volumeKg => 'Total weight lifted',
    ChallengeMetric.calories => 'Calories burned',
    ChallengeMetric.workouts => 'Workouts completed',
    ChallengeMetric.steps => 'Steps',
    ChallengeMetric.protein => 'Protein target days',
    ChallengeMetric.distance => 'Distance covered',
  };

  String get unit => switch (this) {
    ChallengeMetric.volumeKg => 'kg',
    ChallengeMetric.calories => 'kcal',
    ChallengeMetric.workouts => 'sessions',
    ChallengeMetric.steps => 'steps',
    ChallengeMetric.protein => 'days',
    ChallengeMetric.distance => 'km',
  };

  /// "41.3k kg", "1 session", "12.4 km"
  String show(double v) {
    final n = this == ChallengeMetric.distance && v % 1 != 0 ? Fmt.dec1(v) : Fmt.compact(v);
    final one = v == 1 && unit.endsWith('s');
    return '$n ${one ? unit.substring(0, unit.length - 1) : unit}';
  }

  /// Targets worth offering, easiest first.
  List<double> get goals => switch (this) {
    ChallengeMetric.workouts || ChallengeMetric.protein => const [3, 5, 10, 20],
    ChallengeMetric.distance => const [10, 25, 50, 100],
    ChallengeMetric.volumeKg => const [5000, 10000, 25000, 50000],
    ChallengeMetric.calories => const [1000, 2500, 5000, 10000],
    ChallengeMetric.steps => const [50000],
  };
}

class ArenaMember {
  const ArenaMember({
    required this.id,
    required this.name,
    required this.score,
    this.avatarSeed = 0,
    this.isMe = false,
    this.streak = 0,
  });

  final String id;
  final String name;
  final double score;
  final int avatarSeed;
  final bool isMe;
  final int streak;

  ArenaMember copyWith({double? score}) => ArenaMember(
    id: id,
    name: name,
    score: score ?? this.score,
    avatarSeed: avatarSeed,
    isMe: isMe,
    streak: streak,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'score': score,
    'avatarSeed': avatarSeed,
    'isMe': isMe,
    'streak': streak,
  };

  factory ArenaMember.fromJson(Map<dynamic, dynamic> j) => ArenaMember(
    id: j['id'] as String,
    name: j['name'] as String,
    score: (j['score'] as num).toDouble(),
    avatarSeed: (j['avatarSeed'] as num?)?.toInt() ?? 0,
    isMe: j['isMe'] as bool? ?? false,
    streak: (j['streak'] as num?)?.toInt() ?? 0,
  );
}

/// A competition room. Members are ranked by [metric] over the window between
/// [startsAt] and [endsAt].
class Challenge {
  const Challenge({
    required this.id,
    required this.title,
    required this.metric,
    required this.startsAt,
    required this.endsAt,
    required this.members,
    this.goal = 0,
    this.joinCode = '',
    this.accentIndex = 0,
    this.description = '',
  });

  final String id;
  final String title;
  final ChallengeMetric metric;
  final DateTime startsAt;
  final DateTime endsAt;
  final List<ArenaMember> members;
  final double goal;
  final String joinCode;
  final int accentIndex;
  final String description;

  bool get isLive => DateTime.now().isAfter(startsAt) && DateTime.now().isBefore(endsAt);

  Duration get timeLeft => endsAt.difference(DateTime.now());

  List<ArenaMember> get leaderboard {
    final sorted = [...members]..sort((a, b) => b.score.compareTo(a.score));
    return sorted;
  }

  int get myRank {
    final lb = leaderboard;
    final i = lb.indexWhere((m) => m.isMe);
    return i < 0 ? 0 : i + 1;
  }

  ArenaMember? get me => members.where((m) => m.isMe).firstOrNull;

  /// Where you stand, in one line: the gap to whoever is directly ahead, or
  /// your lead if nobody is.
  String get standingLine {
    final lb = leaderboard;
    final i = lb.indexWhere((m) => m.isMe);
    if (i < 0) return 'You are not in this room';
    if (lb.length == 1) return 'Nobody else is here yet. Share the code';
    final mine = lb[i].score;
    if (!isLive) return i == 0 ? 'You won' : '${lb.first.name} won';
    if (i == 0) {
      final lead = mine - lb[1].score;
      return lead > 0 ? 'You lead by ${metric.show(lead)}' : 'Level with ${lb[1].name}';
    }
    final gap = lb[i - 1].score - mine;
    return gap > 0
        ? '${metric.show(gap)} behind ${lb[i - 1].name}'
        : 'Level with ${lb[i - 1].name}';
  }

  /// How far ahead the leader is — the number that makes the room competitive.
  double get gapToLeader {
    final lb = leaderboard;
    if (lb.isEmpty || lb.first.isMe) return 0;
    return lb.first.score - (me?.score ?? 0);
  }

  Challenge copyWith({List<ArenaMember>? members}) => Challenge(
    id: id,
    title: title,
    metric: metric,
    startsAt: startsAt,
    endsAt: endsAt,
    members: members ?? this.members,
    goal: goal,
    joinCode: joinCode,
    accentIndex: accentIndex,
    description: description,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'metric': metric.name,
    'startsAt': startsAt.toIso8601String(),
    'endsAt': endsAt.toIso8601String(),
    'members': members.map((m) => m.toJson()).toList(),
    'goal': goal,
    'joinCode': joinCode,
    'accentIndex': accentIndex,
    'description': description,
  };

  factory Challenge.fromJson(Map<dynamic, dynamic> j) => Challenge(
    id: j['id'] as String,
    title: j['title'] as String,
    metric: ChallengeMetric.values.byName(j['metric'] as String),
    startsAt: DateTime.parse(j['startsAt'] as String),
    endsAt: DateTime.parse(j['endsAt'] as String),
    members: (j['members'] as List).map((m) => ArenaMember.fromJson(m as Map)).toList(),
    goal: (j['goal'] as num?)?.toDouble() ?? 0,
    joinCode: j['joinCode'] as String? ?? '',
    accentIndex: (j['accentIndex'] as num?)?.toInt() ?? 0,
    description: j['description'] as String? ?? '',
  );
}

enum StoryKind { workout, meal, pr, weighIn, text }

/// What sits behind the words: nothing, a photo, or the author's avatar.
enum StoryBackground { plain, photo, avatar }

/// A 24-hour progress story. [stat] / [statLabel] render the big number on the
/// generated card so a story is always shareable proof, not just a photo.
class Story {
  const Story({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.kind,
    required this.createdAt,
    this.headline = '',
    this.stat = '',
    this.statLabel = '',
    this.body = '',
    this.accentIndex = 0,
    this.reactions = 0,
    this.viewed = false,
    this.avatarSeed = 0,
    this.background = StoryBackground.plain,
  });

  final String id;
  final String authorId;
  final String authorName;
  final StoryKind kind;
  final DateTime createdAt;
  final String headline;
  final String stat;
  final String statLabel;
  final String body;
  final int accentIndex;
  final int reactions;
  final bool viewed;
  final int avatarSeed;

  /// A photo background is stored apart from the story, under [photoKey].
  final StoryBackground background;

  String get photoKey => photoKeyFor(id);

  static String photoKeyFor(String id) => 'story_photo:$id';

  bool get isExpired => DateTime.now().difference(createdAt).inHours >= 24;

  Story copyWith({bool? viewed, int? reactions}) => Story(
    id: id,
    authorId: authorId,
    authorName: authorName,
    kind: kind,
    createdAt: createdAt,
    headline: headline,
    stat: stat,
    statLabel: statLabel,
    body: body,
    accentIndex: accentIndex,
    reactions: reactions ?? this.reactions,
    viewed: viewed ?? this.viewed,
    avatarSeed: avatarSeed,
    background: background,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'authorId': authorId,
    'authorName': authorName,
    'kind': kind.name,
    'createdAt': createdAt.toIso8601String(),
    'headline': headline,
    'stat': stat,
    'statLabel': statLabel,
    'body': body,
    'accentIndex': accentIndex,
    'reactions': reactions,
    'viewed': viewed,
    'avatarSeed': avatarSeed,
    'background': background.name,
  };

  factory Story.fromJson(Map<dynamic, dynamic> j) => Story(
    id: j['id'] as String,
    authorId: j['authorId'] as String,
    authorName: j['authorName'] as String,
    kind: StoryKind.values.byName(j['kind'] as String),
    createdAt: DateTime.parse(j['createdAt'] as String),
    headline: j['headline'] as String? ?? '',
    stat: j['stat'] as String? ?? '',
    statLabel: j['statLabel'] as String? ?? '',
    body: j['body'] as String? ?? '',
    accentIndex: (j['accentIndex'] as num?)?.toInt() ?? 0,
    reactions: (j['reactions'] as num?)?.toInt() ?? 0,
    viewed: j['viewed'] as bool? ?? false,
    avatarSeed: (j['avatarSeed'] as num?)?.toInt() ?? 0,
    background: StoryBackground.values.asNameMap()[j['background']] ?? StoryBackground.plain,
  );
}

/// A private 1:1 conversation.
class ChatThread {
  const ChatThread({
    required this.id,
    required this.peerName,
    required this.messages,
    this.peerAvatarSeed = 0,
    this.online = false,
  });

  final String id;
  final String peerName;
  final List<ChatMessage> messages;
  final int peerAvatarSeed;
  final bool online;

  ChatMessage? get last => messages.isEmpty ? null : messages.last;
  int get unread => messages.where((m) => !m.mine && !m.read).length;

  ChatThread copyWith({List<ChatMessage>? messages}) => ChatThread(
    id: id,
    peerName: peerName,
    messages: messages ?? this.messages,
    peerAvatarSeed: peerAvatarSeed,
    online: online,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'peerName': peerName,
    'messages': messages.map((m) => m.toJson()).toList(),
    'peerAvatarSeed': peerAvatarSeed,
    'online': online,
  };

  factory ChatThread.fromJson(Map<dynamic, dynamic> j) => ChatThread(
    id: j['id'] as String,
    peerName: j['peerName'] as String,
    messages: (j['messages'] as List).map((m) => ChatMessage.fromJson(m as Map)).toList(),
    peerAvatarSeed: (j['peerAvatarSeed'] as num?)?.toInt() ?? 0,
    online: j['online'] as bool? ?? false,
  );
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.text,
    required this.mine,
    required this.sentAt,
    this.read = true,
    this.attachedStat,
    this.reaction,
    this.replyToStory,
  });

  final String id;
  final String text;
  final bool mine;
  final DateTime sentAt;
  final bool read;

  /// Optional workout/diet card shared into the chat, e.g. "Push Day • 8,420 kg".
  final String? attachedStat;

  /// A single emoji stuck to the bubble, the way a DM reaction works.
  final String? reaction;

  /// Headline of the story this message replies to, so the bubble can show the
  /// "replied to your story" context instead of arriving with no reference.
  final String? replyToStory;

  ChatMessage copyWith({String? reaction, bool clearReaction = false, bool? read}) => ChatMessage(
    id: id,
    text: text,
    mine: mine,
    sentAt: sentAt,
    read: read ?? this.read,
    attachedStat: attachedStat,
    reaction: clearReaction ? null : (reaction ?? this.reaction),
    replyToStory: replyToStory,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'text': text,
    'mine': mine,
    'sentAt': sentAt.toIso8601String(),
    'read': read,
    'attachedStat': attachedStat,
    'reaction': reaction,
    'replyToStory': replyToStory,
  };

  factory ChatMessage.fromJson(Map<dynamic, dynamic> j) => ChatMessage(
    id: j['id'] as String,
    text: j['text'] as String,
    mine: j['mine'] as bool? ?? false,
    sentAt: DateTime.parse(j['sentAt'] as String),
    read: j['read'] as bool? ?? true,
    attachedStat: j['attachedStat'] as String?,
    reaction: j['reaction'] as String?,
    replyToStory: j['replyToStory'] as String?,
  );
}
