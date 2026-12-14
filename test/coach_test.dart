import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymdiet/core/utils/date_x.dart';
import 'package:gymdiet/data/models/activity.dart';
import 'package:gymdiet/data/models/exercise.dart';
import 'package:gymdiet/data/models/health_day.dart';
import 'package:gymdiet/data/models/nutrition.dart';
import 'package:gymdiet/data/models/progress.dart';
import 'package:gymdiet/data/models/user_profile.dart';
import 'package:gymdiet/data/models/workout.dart';
import 'package:gymdiet/data/seed/exercise_seed.dart';
import 'package:gymdiet/data/seed/food_seed.dart';
import 'package:gymdiet/data/seed/home_workout_seed.dart';
import 'package:gymdiet/services/ai/ai_client.dart';
import 'package:gymdiet/services/ai/ai_prompts.dart';
import 'package:gymdiet/services/ai/anthropic_client.dart';
import 'package:gymdiet/services/ai/coach_brain.dart';
import 'package:gymdiet/services/ai/coach_context.dart';
import 'package:gymdiet/services/ai/coach_markup.dart';
import 'package:gymdiet/services/ai/offline_coach.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

// A Wednesday evening.
final _now = DateTime(2026, 3, 11, 19);

UserProfile _profile({Set<Gear> gear = const {Gear.gym}, FitnessGoal? goal}) => UserProfile(
  id: 'me',
  name: 'Asha',
  sex: Sex.female,
  age: 30,
  heightCm: 168,
  weightKg: 64,
  activity: ActivityLevel.moderate,
  goal: goal ?? FitnessGoal.buildMuscle,
  gear: gear,
);

WorkoutSession _session(int daysAgo, Map<String, (int sets, int reps, double kg)> lifts) {
  final at = _now.subtract(Duration(days: daysAgo, hours: 2));
  return WorkoutSession(
    id: 's$daysAgo',
    routineId: 'r',
    title: 'Push day',
    startedAt: at,
    endedAt: at.add(const Duration(minutes: 50)),
    logs: [
      for (final MapEntry(key: id, value: (sets, reps, kg)) in lifts.entries)
        ExerciseLog(
          exerciseId: id,
          sets: [for (var i = 0; i < sets; i++) SetLog(reps: reps, weightKg: kg, done: true)],
        ),
    ],
  );
}

CoachContext _context({
  UserProfile? profile,
  List<WorkoutSession> sessions = const [],
  List<Routine> routines = const [],
  DietDay? today,
  List<DietDay> week = const [],
  List<BodyLog> body = const [],
  HealthDay? health,
  DateTime? now,
}) => CoachContext(
  profile: profile ?? _profile(),
  stats: LifetimeStats(
    totalWorkouts: sessions.length,
    totalVolumeKg: 0,
    totalSets: 0,
    totalMinutes: 0,
    totalCaloriesBurned: 0,
    currentStreak: 2,
    longestStreak: 5,
  ),
  now: now ?? _now,
  sessions: sessions,
  routines: routines,
  today: today,
  week: week,
  body: body,
  health: health,
);

/// Every button must lead somewhere real.
void _expectValid(String reply, {Iterable<String> routineIds = const []}) {
  final t = CoachText.parse(reply);
  expect(t.body, isNotEmpty);
  expect(t.body, isNot(contains('[[')));
  expect(t.body, isNot(contains('null')));
  for (final a in t.actions) {
    final ok = switch (a.kind) {
      CoachActionKind.start => routineIds.contains(a.value),
      CoachActionKind.workout => HomeWorkoutSeed.byId(a.value) != null,
      CoachActionKind.plan => HomeWorkoutSeed.planById(a.value) != null,
      CoachActionKind.exercise => ExerciseSeed.byId(a.value) != null,
      CoachActionKind.open => CoachAction.places.contains(a.value),
      CoachActionKind.ask => true,
    };
    expect(ok, isTrue, reason: '${a.markup} in:\n$reply');
  }
}

String _ask(String q, CoachContext c, {String previous = ''}) {
  final r = CoachBrain.answer(q, c, previous: previous);
  _expectValid(r, routineIds: c.routines.map((r) => r.id));
  return r;
}

const _lost = 'I did not follow that one';

void main() {
  // ignore: avoid_print
  void show(String q, String r) => print('\n>>> $q\n$r');

  group('phone coach', () {
    final stalled = [
      _session(2, {'bench_press': (3, 6, 60), 'ohp': (3, 8, 35)}),
      _session(7, {'bench_press': (3, 6, 60)}),
      _session(14, {'bench_press': (3, 6, 60)}),
      _session(21, {'bench_press': (3, 8, 60), 'back_squat': (3, 5, 80)}),
      _session(28, {'bench_press': (3, 6, 57.5)}),
    ];

    test('understands what people actually ask', () {
      final c = _context(sessions: stalled);
      for (final q in [
        'Am I training my legs enough?',
        'What should I eat tonight?',
        'How do I break my bench plateau?',
        'Is my protein target right?',
        'what should i do today',
        'Give me a quiet 20 minute home workout',
        'my knee hurts when I squat',
        'how do I do a deadlift',
        'what can I do instead of pull ups',
        'how is my week going',
        'im so sore',
        'should I take creatine?',
        'how many sets should I do',
        'what are my heart rate zones',
        'I want to lose belly fat',
        'how much water should I drink',
        'no motivation today',
        'review my split',
        'Which muscles am I neglecting?',
        'how do i warm up',
        'give me a home plan with no equipment',
        "what's my bench max",
        'hi',
        'thanks!',
        'high protein snack',
        'How long should I rest between sets?',
      ]) {
        final r = _ask(q, c);
        show(q, r);
        expect(r, isNot(contains(_lost)), reason: q);
      }
    });

    test('says so when it does not know, and offers questions that work', () {
      final c = _context(sessions: stalled);
      final t = CoachText.parse(_ask('what is the capital of France', c));
      expect(t.body, startsWith(_lost));
      final offers = t.actions.where((a) => a.kind == CoachActionKind.ask);
      expect(offers, isNotEmpty);
      for (final a in offers) {
        expect(_ask(a.value, c), isNot(contains(_lost)), reason: a.value);
      }
    });

    test('every suggestion and follow-up it offers is one it can answer', () {
      for (final c in [
        _context(),
        _context(sessions: stalled),
        _context(sessions: stalled, now: DateTime(2026, 3, 11, 8)),
      ]) {
        for (final q in CoachBrain.suggestions(c)) {
          final r = _ask(q, c);
          expect(r, isNot(contains(_lost)), reason: q);
          for (final a in CoachText.parse(r).actions.where((a) => a.kind == CoachActionKind.ask)) {
            expect(_ask(a.value, c), isNot(contains(_lost)), reason: a.value);
          }
        }
      }
    });

    test('safety comes before everything else', () {
      final c = _context(sessions: stalled);
      expect(_ask('chest pain during bench press', c), contains('medical help'));
      expect(_ask('should I stop eating to lose fat', c), contains('doctor'));
      expect(_ask('sharp pain in my shoulder, what workout', c), contains('physio'));
    });

    test('sees a real plateau and names the numbers', () {
      final r = _ask('How do I break my bench plateau?', _context(sessions: stalled));
      expect(r, contains('has stalled'));
      expect(r, contains('60 kg for 8'));
      expect(r, contains('55 kg')); // ten percent off, to the nearest 2.5
    });

    test('does not invent a plateau from too little data', () {
      final r = _ask('bench plateau', _context(sessions: stalled.take(2).toList()));
      expect(r, isNot(contains('has stalled')));
      expect(r, contains('twice'));
    });

    test('follow-ups use the question before them', () {
      final c = _context(sessions: stalled);
      expect(_ask('and my back?', c, previous: 'Am I training my legs enough?'), contains('back'));
    });

    test('meals fit what is left and respect a vegetarian log', () {
      DietDay day(String key, List<String> foods) => DietDay(
        dayKey: key,
        entries: [
          for (final id in foods)
            MealEntry.fromFood(id: '$key$id', FoodSeed.byId(id)!, grams: 200, slot: MealSlot.lunch),
        ],
      );
      final veg = [
        for (var i = 1; i <= 3; i++)
          day(_now.subtract(Duration(days: i)).dayKey, ['dal', 'rice_cooked', 'curd']),
      ];
      final r = _ask('what should I eat for dinner', _context(week: veg, today: veg.first));
      for (final meat in ['chicken', 'fish', 'egg']) {
        expect(r.toLowerCase(), isNot(contains(meat)));
      }
    });

    test('only offers gear they have', () {
      final c = _context(profile: _profile(gear: const {}));
      final t = CoachText.parse(_ask('give me a 15 minute workout', c));
      for (final a in t.actions.where((a) => a.kind == CoachActionKind.workout)) {
        expect(HomeWorkoutSeed.byId(a.value)!.gear, isEmpty);
      }
      expect(_ask('what instead of bench press', c), isNot(contains('Dumbbell')));
    });

    test('a quiet workout is quiet', () {
      final t = CoachText.parse(_ask('quiet workout for my flat, 20 min', _context()));
      final picks = t.actions.where((a) => a.kind == CoachActionKind.workout);
      expect(picks, isNotEmpty);
      expect(picks.every((a) => HomeWorkoutSeed.byId(a.value)!.quiet), isTrue);
    });

    test('starts the routine planned for today', () {
      final r = Routine(
        id: 'legs',
        name: 'Leg day',
        weekdays: const [DateTime.wednesday],
        exercises: const [RoutineExercise(exerciseId: 'back_squat')],
      );
      expect(_ask('what should I do today?', _context(routines: [r])), contains('[[start:legs]]'));
    });

    test('poor sleep changes the advice', () {
      final c = _context(health: const HealthDay(dayKey: '2026-03-11', sleepMinutes: 290));
      expect(_ask('I am tired', c), contains('Take it easy'));
      expect(_ask('I am tired', c), contains('4 h 50 min'));
    });

    test('meal and split sheets answer their own task', () async {
      final c = _context(sessions: stalled);
      Future<String> run(AiTask task, String q) async => (await const OfflineCoach().complete(
        AiRequest(system: '', context: c, messages: [AiMessage.user(q)], task: task),
      )).text;
      final meal = await run(AiTask.meal, AiPrompts.mealQuestion(MealSlot.breakfast));
      expect(meal, contains('breakfast'));
      _expectValid(meal);
      _expectValid(await run(AiTask.splitReview, 'Review my split.'));
    });
  });

  group('context', () {
    test('weight trend needs enough data and ignores a single spike', () {
      BodyLog log(int daysAgo, double kg) => BodyLog(
        dayKey: _now.subtract(Duration(days: daysAgo)).dayKey,
        weightKg: kg,
      );
      expect(_context(body: [log(3, 64), log(0, 63)]).weightPerWeek, isNull);
      final c = _context(body: [log(28, 66), log(21, 65.5), log(14, 65), log(7, 64.5), log(0, 64)]);
      expect(c.weightPerWeek, closeTo(-0.5, 0.01));
    });

    test('the briefing is the same for every question asked today', () {
      final s = [
        _session(2, {'bench_press': (3, 6, 60)}),
        _session(9, {'bench_press': (3, 5, 60)}),
      ];
      expect(
        _context(sessions: s, now: DateTime(2026, 3, 11, 9)).toBriefing(),
        _context(sessions: s, now: DateTime(2026, 3, 11, 21)).toBriefing(),
      );
      expect(_context(sessions: s).toBriefing(), contains('Bench Press'));
    });
  });

  group('markup', () {
    test('splits words from buttons and drops what it does not know', () {
      final t = CoachText.parse('Do this.\n[[workout:seven]]\n[[nonsense:x]]\n[[ask:Why?]]');
      expect(t.body, 'Do this.');
      expect(t.actions, const [
        CoachAction(CoachActionKind.workout, 'seven'),
        CoachAction(CoachActionKind.ask, 'Why?'),
      ]);
    });

    test('a half-arrived tag never shows', () {
      const full = 'Go.\n[[workout:seven]]';
      for (var i = 0; i <= full.length; i++) {
        expect(CoachText.parse(full.substring(0, i)).body, isNot(contains('[')), reason: '$i');
      }
    });

    test('formats headings, lists and bold', () {
      final b = CoachBlock.parse('## Plan\nFirst **this** now\n- one\n- two\n1. three');
      expect(b.map((x) => x.kind), [
        CoachBlockKind.heading,
        CoachBlockKind.paragraph,
        CoachBlockKind.bullet,
        CoachBlockKind.bullet,
        CoachBlockKind.numbered,
      ]);
      expect(b[1].spans.where((s) => s.bold).single.text, 'this');
      expect(CoachBlock.parse('still **typ').single.spans.every((s) => !s.bold), isTrue);
    });
  });

  group('cloud coach', () {
    final request = AiRequest(
      system: 'static',
      context: _context(),
      messages: const [AiMessage.user('a'), AiMessage.assistant('b'), AiMessage.user('c')],
      timeout: const Duration(milliseconds: 300),
    );

    String sse(List<Map<String, dynamic>> events) =>
        events.map((e) => 'event: ${e['type']}\ndata: ${jsonEncode(e)}\n\n').join();
    Map<String, dynamic> text(String t) => {
      'type': 'content_block_delta',
      'index': 1,
      'delta': {'type': 'text_delta', 'text': t},
    };
    final ok = sse([
      {
        'type': 'message_start',
        'message': {
          'usage': {'input_tokens': 10, 'cache_read_input_tokens': 900},
        },
      },
      {
        'type': 'content_block_delta',
        'index': 0,
        'delta': {'type': 'thinking_delta', 'thinking': 'secret'},
      },
      text('Hello '),
      text('नमस्ते'),
      {
        'type': 'message_delta',
        'delta': {'stop_reason': 'end_turn'},
        'usage': {'output_tokens': 5},
      },
      {'type': 'message_stop'},
    ]);

    AnthropicClient client(
      FutureOr<http.StreamedResponse> Function(http.BaseRequest, int call) handler, {
      String model = AnthropicClient.defaultModel,
    }) {
      var calls = 0;
      return AnthropicClient(
        apiKey: 'test',
        model: model,
        backoff: const Duration(milliseconds: 1),
        httpClient: MockClient.streaming((r, _) async => handler(r, ++calls)),
      );
    }

    http.StreamedResponse reply(String body, [int status = 200]) =>
        http.StreamedResponse(Stream.value(utf8.encode(body)), status);

    test('streams text, hides thinking, and records what was cached', () async {
      final c = client((_, _) => reply(ok));
      expect((await c.complete(request)).text, 'Hello नमस्ते');
      expect(c.lastUsage.cacheRead, 900);
      expect(c.lastUsage.output, 5);
    });

    test('caches the static prompt and keeps room for thinking', () {
      final body = client((_, _) => reply(ok)).bodyFor(request);
      final system = body['system'] as List;
      expect((system.first as Map)['cache_control'], isNotNull);
      expect((system.last as Map)['cache_control'], isNull);
      final messages = body['messages'] as List;
      expect(jsonEncode(messages.last), contains('cache_control'));
      expect(jsonEncode(messages.first), isNot(contains('cache_control')));
      expect(body['max_tokens'], greaterThanOrEqualTo(8000));
      expect(body['fallbacks'], 'default');
      for (final banned in ['temperature', 'top_p', 'top_k']) {
        expect(body, isNot(contains(banned)));
      }
    });

    test('older Haiku gets no options it would reject', () {
      final body = client((_, _) => reply(ok), model: 'claude-haiku-4-5').bodyFor(request);
      expect(body.keys, isNot(contains('thinking')));
      expect(body.keys, isNot(contains('output_config')));
      expect(body.keys, isNot(contains('fallbacks')));
    });

    test('retries when busy, but not a bad key', () async {
      var calls = 0;
      final c = client((_, n) {
        calls = n;
        return n < 3 ? reply('{"error":{"message":"busy"}}', 529) : reply(ok);
      });
      expect((await c.complete(request)).text, isNotEmpty);
      expect(calls, 3);

      final bad = client((_, n) {
        calls = n;
        return reply('{"error":{"message":"no"}}', 401);
      });
      await expectLater(
        bad.complete(request),
        throwsA(isA<AiException>().having((e) => e.kind, 'kind', AiFailure.auth)),
      );
      expect(calls, 1);
    });

    test('never repeats itself after words have been shown', () async {
      var calls = 0;
      final c = client((_, n) {
        calls = n;
        return reply(sse([text('Half')]));
      });
      final got = <String>[];
      await expectLater(c.stream(request).forEach(got.add), throwsA(isA<AiException>()));
      expect(got, ['Half']);
      expect(calls, 1);
    });

    test('gives up on silence', () async {
      final quiet = StreamController<List<int>>();
      final c = client((_, _) => http.StreamedResponse(quiet.stream, 200));
      await expectLater(
        c.complete(request),
        throwsA(isA<AiException>().having((e) => e.kind, 'kind', AiFailure.timeout)),
      );
      unawaited(quiet.close());
    });

    test('a refusal is reported as one', () async {
      final c = client(
        (_, _) => reply(
          sse([
            {
              'type': 'message_delta',
              'delta': {'stop_reason': 'refusal'},
            },
            {'type': 'message_stop'},
          ]),
        ),
      );
      await expectLater(
        c.complete(request),
        throwsA(isA<AiException>().having((e) => e.kind, 'kind', AiFailure.refused)),
      );
    });

    test('leaving aborts the request', () async {
      final aborted = Completer<void>();
      final body = StreamController<List<int>>();
      final c = client((r, _) {
        unawaited((r as http.Abortable).abortTrigger!.then((_) => aborted.complete()));
        return http.StreamedResponse(body.stream, 200);
      });
      final sub = c.stream(request).listen((_) {});
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await sub.cancel();
      await aborted.future.timeout(const Duration(seconds: 1));
      unawaited(body.close());
    });
  });

  test('a runner is answered about running', () {
    WorkoutSession run(int daysAgo, double km) => WorkoutSession(
      id: 'r$daysAgo',
      routineId: '',
      title: 'Evening run',
      startedAt: _now.subtract(Duration(days: daysAgo, hours: 1)),
      endedAt: _now.subtract(Duration(days: daysAgo)),
      logs: [ExerciseLog(exerciseId: 'treadmill_run', sets: [], durationMin: 30)],
      activity: ActivitySummary(
        type: ActivityType.run,
        distanceM: km * 1000,
        movingSec: (km * 330).round(),
      ),
    );

    for (final q in ['how was my last run', 'how do I run faster', 'help me train for a 10k']) {
      final none = CoachBrain.answer(q, _context());
      expect(none, contains('[[open:run]]'), reason: q);
      _expectValid(none);
      final some = CoachBrain.answer(q, _context(sessions: [run(1, 5)]));
      expect(some, contains('5.00 km in 27:30, 5:30 per km'), reason: q);
      _expectValid(some);
    }
    // Too much, too soon.
    final jump = CoachBrain.answer('my runs', _context(sessions: [run(1, 12), run(9, 6)]));
    expect(jump, contains('Hold it there'));

    final week = CoachBrain.answer('how is my week going', _context(sessions: [run(1, 5)]));
    expect(week, contains('5.0 km covered'));
    expect(week, isNot(contains('kg lifted')));
    expect(_context(sessions: [run(1, 5)]).toBriefing(), contains('5.00 km in 27:30'));
  });
}
