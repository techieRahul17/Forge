import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymdiet/core/providers/app_providers.dart';
import 'package:gymdiet/data/models/achievement.dart';
import 'package:gymdiet/data/models/activity.dart';
import 'package:gymdiet/data/models/arena_tier.dart';
import 'package:gymdiet/data/models/social.dart';
import 'package:gymdiet/data/models/workout.dart';
import 'package:gymdiet/data/repositories/local_store.dart';
import 'package:gymdiet/features/arena/presentation/arena_screen.dart';
import 'package:gymdiet/features/arena/presentation/game_widgets.dart';
import 'package:gymdiet/features/arena/presentation/ladder_screen.dart';
import 'package:gymdiet/features/arena/providers/arena_provider.dart';
import 'package:gymdiet/features/rewards/presentation/rewards_screen.dart';
import 'package:gymdiet/features/rewards/providers/rewards_provider.dart';
import 'package:gymdiet/features/workout/providers/workout_provider.dart';

final _now = DateTime.now();

WorkoutSession _lift(String id, int daysAgo, double kg) => WorkoutSession(
  id: id,
  routineId: 'r',
  title: 'Lift',
  startedAt: _now.subtract(Duration(days: daysAgo, hours: 1)),
  endedAt: _now.subtract(Duration(days: daysAgo)),
  caloriesBurned: 200,
  logs: [
    ExerciseLog(
      exerciseId: 'bench_press',
      sets: [SetLog(reps: 10, weightKg: kg, done: true)],
    ),
  ],
);

WorkoutSession _run(String id, int daysAgo, double km) => WorkoutSession(
  id: id,
  routineId: '',
  title: 'Run',
  startedAt: _now.subtract(Duration(days: daysAgo, hours: 1)),
  endedAt: _now.subtract(Duration(days: daysAgo)),
  logs: [],
  activity: ActivitySummary(type: ActivityType.run, distanceM: km * 1000, movingSec: 1800),
);

Challenge _room(
  ChallengeMetric m, {
  double mine = 0,
  List<double> rivals = const [],
  int days = 3,
}) => Challenge(
  id: 'c',
  title: 'Room',
  metric: m,
  startsAt: _now.subtract(Duration(days: days)),
  endsAt: _now.add(const Duration(days: 4)),
  members: [
    ArenaMember(id: 'me', name: 'Asha', score: mine, isMe: true),
    for (final (i, s) in rivals.indexed) ArenaMember(id: '$i', name: 'Rival$i', score: s),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('rooms', () {
    double score(ChallengeMetric m) => roomScore(_room(m), [
      _lift('a', 1, 50),
      _run('b', 2, 5),
      _lift('old', 30, 500),
    ], proteinDays: (_, _) => 2);

    test('only count what was logged while they are open', () {
      expect(score(ChallengeMetric.volumeKg), 500);
      expect(score(ChallengeMetric.workouts), 2);
      expect(score(ChallengeMetric.calories), 200);
      expect(score(ChallengeMetric.distance), 5);
      expect(score(ChallengeMetric.protein), 2);
    });

    test('say where you stand', () {
      String line(double me, List<double> r) =>
          _room(ChallengeMetric.workouts, mine: me, rivals: r).standingLine;
      expect(line(2, [5, 3]), '1 session behind Rival1');
      expect(line(6, [5, 3]), 'You lead by 1 session');
      expect(line(5, [5]), 'Level with Rival0');
      expect(line(0, []), contains('Share the code'));
    });

    test('every metric on offer can be scored and has sane targets', () {
      expect(ChallengeMetric.playable, isNot(contains(ChallengeMetric.steps)));
      for (final m in ChallengeMetric.playable) {
        expect(score(m), greaterThan(0), reason: m.name);
        expect(m.goals.first, greaterThan(0));
      }
      expect(ChallengeMetric.workouts.goals.last, lessThan(50));
    });
  });

  test('one set of metals for badges and arenas', () {
    final metals = {for (final t in AchieveTier.values) t.color};
    for (final a in ForgeArena.values) {
      expect(metals, contains(a.accent), reason: a.label);
    }
    final order = [
      for (final a in ForgeArena.values) [...metals].indexOf(a.accent),
    ];
    expect(order, [...order]..sort());
  });

  test('badge ids are unique and every shelf has something on it', () {
    final ids = {for (final a in Achievement.catalog) a.id};
    expect(ids, hasLength(Achievement.catalog.length));
    expect({for (final a in Achievement.catalog) a.metric.group}, BadgeGroup.values.toSet());
  });

  test('ordinals', () {
    expect([1, 2, 3, 4, 11, 12, 13, 21, 22, 111].map(ordinal), [
      '1st', '2nd', '3rd', '4th', '11th', '12th', '13th', '21st', '22nd', '111th', //
    ]);
  });

  group('with a store', () {
    late ProviderContainer c;

    setUp(() async {
      final store = await LocalStore.initForTests();
      c = ProviderContainer(overrides: [localStoreProvider.overrideWithValue(store)]);
      addTearDown(c.dispose);
      await c.read(sessionsProvider.notifier).save(_lift('a', 3, 50));
      await c.read(sessionsProvider.notifier).save(_run('b', 0, 5));
    });

    test('a run earns trophies for itself, its distance and the streak', () {
      // 18 for the session, 20 for 5 km, 6 for the streak day.
      expect(c.read(trophiesEarnedProvider('b')), 44);
      final total = c.read(trophyBreakdownProvider).fold(0, (s, x) => s + x.points);
      expect(total, c.read(trophiesProvider));
    });

    for (final (name, screen) in [
      ('arena', const ArenaScreen()),
      ('ladder', const LadderScreen()),
      ('badges', const RewardsScreen()),
      ('cheats', const RewardsScreen(cheats: true)),
    ]) {
      for (final size in const [Size(320, 640), Size(1280, 800)]) {
        testWidgets('$name fits ${size.width.round()} wide with large text', (tester) async {
          tester.view
            ..physicalSize = size
            ..devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: c,
              child: MaterialApp(
                home: MediaQuery(
                  data: MediaQueryData(size: size, textScaler: const TextScaler.linear(1.3)),
                  child: screen,
                ),
              ),
            ),
          );
          await tester.pump(const Duration(seconds: 1));
          expect(tester.takeException(), isNull);
          await tester.drag(find.byType(Scrollable).last, const Offset(0, -600));
          await tester.pump(const Duration(seconds: 1));
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
