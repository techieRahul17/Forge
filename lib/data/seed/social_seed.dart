import '../models/social.dart';

/// Demo arena rooms, stories and chats so every screen has real-feeling content
/// before a backend exists. `ArenaRepository` merges the user's live score into
/// the member marked `isMe`.
abstract final class SocialSeed {
  static DateTime _daysFromNow(int d) => DateTime.now().add(Duration(days: d));
  static DateTime _hoursAgo(int h) => DateTime.now().subtract(Duration(hours: h));

  static List<Challenge> challenges() => [
        Challenge(
          id: 'arena_iron',
          title: 'Iron League — Week 34',
          description: 'Every kilo you move counts. Top 3 keep their badge.',
          metric: ChallengeMetric.volumeKg,
          startsAt: _daysFromNow(-3),
          endsAt: _daysFromNow(4),
          goal: 60000,
          joinCode: 'IRON34',
          accentIndex: 0,
          members: const [
            ArenaMember(id: 'me', name: 'You', score: 0, isMe: true, avatarSeed: 1, streak: 5),
            ArenaMember(id: 'u_arjun', name: 'Arjun', score: 41250, avatarSeed: 2, streak: 12),
            ArenaMember(id: 'u_meera', name: 'Meera', score: 38900, avatarSeed: 3, streak: 9),
            ArenaMember(id: 'u_dev', name: 'Dev', score: 27400, avatarSeed: 4, streak: 3),
            ArenaMember(id: 'u_sana', name: 'Sana', score: 22150, avatarSeed: 5, streak: 7),
            ArenaMember(id: 'u_kabir', name: 'Kabir', score: 15600, avatarSeed: 6, streak: 2),
          ],
        ),
        Challenge(
          id: 'arena_burn',
          title: 'Burn Sprint',
          description: '7 days. Most calories torched wins bragging rights.',
          metric: ChallengeMetric.calories,
          startsAt: _daysFromNow(-1),
          endsAt: _daysFromNow(6),
          goal: 4000,
          joinCode: 'BURN7',
          accentIndex: 1,
          members: const [
            ArenaMember(id: 'me', name: 'You', score: 0, isMe: true, avatarSeed: 1),
            ArenaMember(id: 'u_meera', name: 'Meera', score: 2870, avatarSeed: 3),
            ArenaMember(id: 'u_rhea', name: 'Rhea', score: 2540, avatarSeed: 7),
            ArenaMember(id: 'u_dev', name: 'Dev', score: 1980, avatarSeed: 4),
          ],
        ),
        Challenge(
          id: 'arena_consistency',
          title: 'No Skip November',
          description: 'Show up. That is the whole challenge.',
          metric: ChallengeMetric.workouts,
          startsAt: _daysFromNow(-10),
          endsAt: _daysFromNow(20),
          goal: 20,
          joinCode: 'NOSKIP',
          accentIndex: 2,
          members: const [
            ArenaMember(id: 'me', name: 'You', score: 0, isMe: true, avatarSeed: 1),
            ArenaMember(id: 'u_arjun', name: 'Arjun', score: 9, avatarSeed: 2),
            ArenaMember(id: 'u_kabir', name: 'Kabir', score: 8, avatarSeed: 6),
            ArenaMember(id: 'u_sana', name: 'Sana', score: 7, avatarSeed: 5),
            ArenaMember(id: 'u_rhea', name: 'Rhea', score: 5, avatarSeed: 7),
          ],
        ),
      ];

  static List<Story> stories() => [
        Story(
          id: 's1',
          authorId: 'u_arjun',
          authorName: 'Arjun',
          kind: StoryKind.pr,
          createdAt: _hoursAgo(2),
          headline: 'New bench PR',
          stat: '102.5 kg',
          statLabel: 'estimated 1RM',
          body: 'Six weeks of grinding 5s finally paid off.',
          accentIndex: 0,
          reactions: 14,
          avatarSeed: 2,
        ),
        Story(
          id: 's2',
          authorId: 'u_meera',
          authorName: 'Meera',
          kind: StoryKind.workout,
          createdAt: _hoursAgo(5),
          headline: 'Leg Day done',
          stat: '11,240 kg',
          statLabel: 'total volume',
          body: 'Could not walk down the stairs after. Worth it.',
          accentIndex: 2,
          reactions: 22,
          avatarSeed: 3,
        ),
        Story(
          id: 's3',
          authorId: 'u_sana',
          authorName: 'Sana',
          kind: StoryKind.weighIn,
          createdAt: _hoursAgo(9),
          headline: 'Down 4.2 kg',
          stat: '-4.2 kg',
          statLabel: 'in 8 weeks',
          body: 'Slow and steady. No crash diets.',
          accentIndex: 3,
          reactions: 41,
          avatarSeed: 5,
        ),
        Story(
          id: 's4',
          authorId: 'u_dev',
          authorName: 'Dev',
          kind: StoryKind.meal,
          createdAt: _hoursAgo(14),
          headline: 'Protein target hit',
          stat: '168 g',
          statLabel: 'protein today',
          body: 'Paneer, whey, dal. Repeat.',
          accentIndex: 1,
          reactions: 8,
          avatarSeed: 4,
        ),
      ];

  static List<ChatThread> threads() => [
        ChatThread(
          id: 't_arjun',
          peerName: 'Arjun',
          peerAvatarSeed: 2,
          online: true,
          messages: [
            ChatMessage(
              id: 'm1',
              text: 'Bro you seeing the Iron League board? I am 41k already',
              mine: false,
              sentAt: _hoursAgo(4),
            ),
            ChatMessage(
              id: 'm2',
              text: 'Give me till Sunday',
              mine: true,
              sentAt: _hoursAgo(3),
            ),
            ChatMessage(
              id: 'm3',
              text: 'Bet. Sending you my push day if you want it',
              mine: false,
              sentAt: _hoursAgo(3),
              read: false,
              attachedStat: 'Push Day • 5 exercises • 18 sets',
            ),
          ],
        ),
        ChatThread(
          id: 't_meera',
          peerName: 'Meera',
          peerAvatarSeed: 3,
          messages: [
            ChatMessage(
              id: 'm4',
              text: 'How much protein are you getting on rest days?',
              mine: false,
              sentAt: _hoursAgo(26),
            ),
            ChatMessage(
              id: 'm5',
              text: 'Same as training days, around 150 g',
              mine: true,
              sentAt: _hoursAgo(25),
            ),
          ],
        ),
        ChatThread(
          id: 't_coach_group',
          peerName: 'Sana',
          peerAvatarSeed: 5,
          messages: [
            ChatMessage(
              id: 'm6',
              text: 'Congrats on the streak! 🔥',
              mine: false,
              sentAt: _hoursAgo(40),
              read: false,
            ),
          ],
        ),
      ];
}
