import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/utils/date_x.dart';
import '../../../data/models/nutrition.dart';
import '../../../data/models/settings.dart';
import '../../../data/repositories/local_store.dart';
import '../../../services/ai/ai_client.dart';
import '../../../services/ai/ai_prompts.dart';
import '../../../services/ai/coach_brain.dart';
import '../../../services/ai/coach_context.dart';
import '../../../services/ai/offline_coach.dart';
import '../../devices/providers/health_provider.dart';
import '../../diet/providers/diet_provider.dart';
import '../../profile/providers/profile_provider.dart';
import '../../progress/providers/progress_provider.dart';
import '../../workout/providers/plan_provider.dart';
import '../../workout/providers/workout_provider.dart';

/// The athlete snapshot handed to every AI call. Recomputed whenever anything
/// it reads changes, so the coach is never answering with stale numbers.
final coachContextProvider = Provider<CoachContext?>((ref) {
  final profile = ref.watch(profileProvider);
  if (profile == null) return null;

  final now = DateTime.now();
  final last = ref.watch(lastSessionProvider);
  final plan = ref.watch(planStatusProvider);
  final diet = ref.watch(dietRepositoryProvider);
  final today = ref.watch(todayDietProvider);
  return CoachContext(
    profile: profile,
    stats: ref.watch(lifetimeStatsProvider),
    now: now,
    today: today,
    week: [for (final d in Dates.lastNDays(7)) d.isSameDay(now) ? today : diet.dayFor(d.dayKey)],
    sessions: ref.watch(sessionsProvider).where((s) => s.isFinished).toList()
      ..sort((a, b) => b.startedAt.compareTo(a.startedAt)),
    routines: ref.watch(routinesProvider),
    body: ref.watch(bodyLogsProvider),
    prs: last == null ? const [] : ref.watch(sessionPrsProvider(last)),
    health: ref.watch(todayHealthProvider),
    plan: plan == null || plan.finished
        ? null
        : (plan: plan.plan, done: plan.done.length, next: plan.next),
  );
});

/// Questions worth asking right now, from the logs.
final coachSuggestionsProvider = Provider<List<String>>((ref) {
  final c = ref.watch(coachContextProvider);
  return c == null ? const [] : CoachBrain.suggestions(c).take(5).toList();
});

// -------------------------------------------------------------------- chat

class CoachChat {
  const CoachChat({this.messages = const [], this.busy = false});

  final List<CoachMessage> messages;
  final bool busy;
}

/// The conversation. The reply is added empty and filled in as it arrives.
class CoachNotifier extends StateNotifier<CoachChat> {
  CoachNotifier(this._ref, this._store) : super(CoachChat(messages: _load(_store)));

  final Ref _ref;
  final LocalStore _store;
  StreamSubscription<String>? _reply;

  static const _kept = 60;

  static List<CoachMessage> _load(LocalStore store) {
    try {
      return [for (final j in store.getList(LocalStore.kCoachChat)) CoachMessage.fromJson(j)];
    } catch (_) {
      return const [];
    }
  }

  void _save() {
    final m = state.messages;
    final recent = m.length > _kept ? m.sublist(m.length - _kept) : m;
    unawaited(
      _store.putList(LocalStore.kCoachChat, [
        for (final x in recent)
          if (x.text.isNotEmpty) x.toJson(),
      ]),
    );
  }

  void ask(String question) {
    final text = question.trim();
    if (text.isEmpty || state.busy) return;
    final user = CoachMessage(
      id: const Uuid().v4(),
      text: text,
      fromCoach: false,
      at: DateTime.now(),
    );
    _answer([...state.messages, user]);
  }

  /// Asks the last question again, replacing the answer it got.
  void retry() {
    if (state.busy) return;
    final i = state.messages.lastIndexWhere((m) => !m.fromCoach);
    if (i >= 0) _answer(state.messages.sublist(0, i + 1));
  }

  void _answer(List<CoachMessage> history) {
    final context = _ref.read(coachContextProvider);
    if (context == null) return;

    final id = const Uuid().v4();
    state = CoachChat(
      messages: [
        ...history,
        CoachMessage(id: id, text: '', fromCoach: true, at: DateTime.now(), pending: true),
      ],
      busy: true,
    );
    _save();

    final request = AiRequest(
      system: AiPrompts.chat,
      context: context,
      messages: _window(history),
      effort: AiEffort.low,
    );
    final client = _ref.read(aiClientProvider);
    final text = StringBuffer();
    _reply = client
        .stream(request)
        .listen(
          (chunk) {
            text.write(chunk);
            _set(id, text.toString(), pending: true);
          },
          onError: (Object e) {
            unawaited(_reply?.cancel());
            final reason = e is AiException ? e.reason : 'something went wrong';
            if (text.isNotEmpty) {
              _finish(id, text.toString(), note: 'Cut short because $reason.');
            } else {
              // Never leave a question unanswered over a bad connection.
              unawaited(
                _ref.read(offlineCoachProvider).complete(request).then((reply) {
                  _finish(
                    id,
                    reply.text,
                    note: '${_upper(reason)}, so this answer came from your phone.',
                  );
                }),
              );
            }
          },
          onDone: () => _finish(
            id,
            text.toString(),
            note: text.toString().trim().isEmpty ? 'No answer came back.' : '',
          ),
          cancelOnError: true,
        );
  }

  static String _upper(String s) => '${s[0].toUpperCase()}${s.substring(1)}';

  /// Enough history for follow-ups. It grows to twenty messages and then drops
  /// ten at a time, so most questions still start with bytes already cached.
  static List<AiMessage> _window(List<CoachMessage> all) {
    final said = [
      for (final m in all)
        if (m.text.trim().isNotEmpty) m,
    ];
    var start = said.length <= 20 ? 0 : ((said.length - 20) / 10).ceil() * 10;
    while (start < said.length && said[start].fromCoach) {
      start++;
    }
    return [
      for (final m in said.skip(start))
        m.fromCoach ? AiMessage.assistant(m.text) : AiMessage.user(m.text),
    ];
  }

  /// Keeps what has arrived so far and stops the request.
  void stop() {
    unawaited(_reply?.cancel());
    final last = state.messages.lastOrNull;
    if (last == null || !last.pending) return;
    if (last.text.trim().isEmpty) {
      state = CoachChat(messages: state.messages.sublist(0, state.messages.length - 1));
      _save();
    } else {
      _finish(last.id, last.text, note: 'Stopped.');
    }
  }

  void _finish(String id, String text, {String note = ''}) {
    if (!mounted) return;
    _reply = null;
    _set(id, text.trim(), pending: false, note: note);
    state = CoachChat(messages: state.messages);
    _save();
  }

  void _set(String id, String text, {required bool pending, String note = ''}) {
    if (!mounted) return;
    state = CoachChat(
      busy: state.busy,
      messages: [
        for (final m in state.messages)
          if (m.id == id)
            CoachMessage(
              id: id,
              text: text,
              fromCoach: true,
              at: m.at,
              pending: pending,
              note: note,
            )
          else
            m,
      ],
    );
  }

  void clear() {
    unawaited(_reply?.cancel());
    state = const CoachChat();
    unawaited(_store.delete(LocalStore.kCoachChat));
  }

  @override
  void dispose() {
    unawaited(_reply?.cancel());
    super.dispose();
  }
}

final coachChatProvider = StateNotifierProvider<CoachNotifier, CoachChat>(
  (ref) => CoachNotifier(ref, ref.watch(localStoreProvider)),
);

// ---------------------------------------------------------------- one-shots

/// The coach outside the chat screen. Every one of these falls back to the
/// phone, so none of them can fail in front of the athlete.
class CoachOneShot {
  const CoachOneShot(this._ref);
  final Ref _ref;

  static const _line = AiMessage.user('Write it now.');

  Future<String> _short(AiTask task, String system, String fallback) async {
    final context = _ref.read(coachContextProvider);
    if (context == null) return fallback;
    final request = AiRequest(
      system: system,
      context: context,
      messages: const [_line],
      task: task,
      effort: AiEffort.low,
      timeout: const Duration(seconds: 12),
    );
    try {
      final reply = await _ref.read(aiClientProvider).complete(request);
      return reply.text.isEmpty ? fallback : reply.text;
    } on AiException {
      return (await _ref.read(offlineCoachProvider).complete(request)).text;
    }
  }

  /// The phone's version of [celebrate], with no waiting.
  String celebrateNow() {
    final c = _ref.read(coachContextProvider);
    final s = c?.lastSession;
    if (c == null || s == null) return 'Session logged. Good work.';
    return OfflineCoach.celebrate(
      volumeKg: s.totalVolume,
      sets: s.totalSets,
      minutes: s.duration.inMinutes,
      calories: s.caloriesBurned,
      streak: c.stats.currentStreak,
      hasPr: c.prs.isNotEmpty,
      name: c.profile.name,
    );
  }

  /// The line on the celebration screen.
  Future<String> celebrate() async => _ref.read(lastSessionProvider) == null
      ? 'Session logged. Good work.'
      : _short(AiTask.celebrate, AiPrompts.postWorkout, 'Session logged. Good work.');

  /// The line that goes into tomorrow's 6am notification.
  Future<String> dailyLine() => _short(
    AiTask.daily,
    AiPrompts.dailyMotivation,
    OfflineCoach.daily(seed: DateTime.now().day, streak: 0, plannedRoutine: null),
  );

  /// "What should I eat for X?", streamed into the diet tab's sheet.
  Stream<String> mealIdeas(MealSlot slot) =>
      _long(AiTask.meal, AiPrompts.mealSuggestion, AiPrompts.mealQuestion(slot));

  /// Critique of the saved split, streamed into the routines screen.
  Stream<String> reviewRoutines() =>
      _long(AiTask.splitReview, AiPrompts.routineReview, 'Review my split.');

  Stream<String> _long(AiTask task, String system, String question) async* {
    final context = _ref.read(coachContextProvider);
    if (context == null) return;
    final request = AiRequest(
      system: system,
      context: context,
      messages: [AiMessage.user(question)],
      task: task,
    );
    var started = false;
    try {
      await for (final chunk in _ref.read(aiClientProvider).stream(request)) {
        started = true;
        yield chunk;
      }
    } on AiException catch (e) {
      if (started) {
        yield '\n\nCut short because ${e.reason}.';
      } else {
        yield* _ref.read(offlineCoachProvider).stream(request);
      }
    }
  }
}

final coachOneShotProvider = Provider((ref) => CoachOneShot(ref));

/// The nudge on the home screen: always instant, always on the phone.
final homeNudgeProvider = Provider<String>((ref) {
  final summary = ref.watch(macroSummaryProvider);
  if (summary == null) return 'Set up your profile to get started.';
  return OfflineCoach.nudge(
    kcalEaten: summary.kcal,
    kcalTarget: summary.kcalTarget,
    proteinEaten: summary.protein,
    proteinTarget: summary.proteinTarget,
    trainedToday: ref.watch(trainedTodayProvider),
    hour: DateTime.now().hour,
  );
});
