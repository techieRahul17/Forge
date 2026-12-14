import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/providers/app_providers.dart';
import '../../../data/models/nutrition.dart';
import '../../../data/models/settings.dart';
import '../../../services/ai/ai_client.dart';
import '../../../services/ai/ai_prompts.dart';
import '../../../services/ai/offline_coach.dart';
import '../../diet/providers/diet_provider.dart';
import '../../profile/providers/profile_provider.dart';
import '../../progress/providers/progress_provider.dart';
import '../../workout/providers/workout_provider.dart';

/// The athlete snapshot handed to every AI call. Recomputed whenever anything
/// it reads changes, so the coach is never answering with stale numbers.
final coachContextProvider = Provider<CoachContext?>((ref) {
  final profile = ref.watch(profileProvider);
  if (profile == null) return null;

  final lastSession = ref.watch(lastSessionProvider);
  return CoachContext(
    profile: profile,
    stats: ref.watch(lifetimeStatsProvider),
    today: ref.watch(todayDietProvider),
    lastSession: lastSession,
    latestBody: ref.watch(latestBodyLogProvider),
    prs: lastSession == null ? const [] : ref.watch(sessionPrsProvider(lastSession)),
    plannedToday: ref.watch(todaysRoutinesProvider),
  );
});

class CoachChat {
  const CoachChat({this.messages = const [], this.busy = false, this.error});

  final List<CoachMessage> messages;
  final bool busy;
  final String? error;

  CoachChat copyWith({List<CoachMessage>? messages, bool? busy, String? error}) =>
      CoachChat(messages: messages ?? this.messages, busy: busy ?? this.busy, error: error);
}

/// Streaming conversation with the coach.
///
/// The reply is appended as an empty message first and then filled in chunk by
/// chunk, so the UI renders a live typing effect for both the cloud client and
/// the offline fallback.
class CoachNotifier extends StateNotifier<CoachChat> {
  CoachNotifier(this._ref) : super(const CoachChat());

  final Ref _ref;

  static const _opener =
      "I'm your coach. Ask me about your training, your macros, or what to do "
      "about a plateau. I can see your logs.";

  void seed() {
    if (state.messages.isNotEmpty) return;
    state = state.copyWith(
      messages: [CoachMessage(id: 'seed', text: _opener, fromCoach: true, at: DateTime.now())],
    );
  }

  Future<void> ask(String question) async {
    final ctx = _ref.read(coachContextProvider);
    if (ctx == null || question.trim().isEmpty || state.busy) return;

    final user = CoachMessage(
      id: const Uuid().v4(),
      text: question.trim(),
      fromCoach: false,
      at: DateTime.now(),
    );
    final replyId = const Uuid().v4();
    final reply = CoachMessage(
      id: replyId,
      text: '',
      fromCoach: true,
      at: DateTime.now(),
      pending: true,
    );

    state = state.copyWith(messages: [...state.messages, user, reply], busy: true);

    final client = _ref.read(aiClientProvider);
    final request = AiRequest(
      system: AiPrompts.chat(ctx),
      messages: [
        // Send the running conversation so follow-ups make sense.
        for (final m in state.messages.where((m) => m.id != 'seed' && !m.pending))
          m.fromCoach ? AiMessage.assistant(m.text) : AiMessage.user(m.text),
      ],
      maxTokens: 700,
    );

    final buffer = StringBuffer();
    try {
      await for (final chunk in client.stream(request)) {
        buffer.write(chunk);
        _replace(replyId, buffer.toString(), pending: true);
      }
      _replace(replyId, buffer.toString().trim(), pending: false);
      state = state.copyWith(busy: false);
    } on AiException catch (e) {
      _replace(
        replyId,
        e.isAuthFailure
            ? 'I need an API key to answer that. Add one in Settings. Until then '
                  'I can still handle the basics.'
            : 'Could not reach the coach right now (${e.message}).',
        pending: false,
      );
      state = state.copyWith(busy: false, error: e.message);
    } catch (e) {
      _replace(replyId, 'Something went wrong: $e', pending: false);
      state = state.copyWith(busy: false, error: '$e');
    }
  }

  void _replace(String id, String text, {required bool pending}) {
    state = state.copyWith(
      messages: [
        for (final m in state.messages)
          if (m.id == id)
            CoachMessage(id: m.id, text: text, fromCoach: true, at: m.at, pending: pending)
          else
            m,
      ],
    );
  }

  void clear() => state = const CoachChat();
}

final coachChatProvider = StateNotifierProvider<CoachNotifier, CoachChat>(
  (ref) => CoachNotifier(ref),
);

/// One-shot helpers used outside the chat screen.
class CoachOneShot {
  const CoachOneShot(this._ref);
  final Ref _ref;

  /// Post-workout celebration line. Falls back to the deterministic offline
  /// line immediately so the screen never shows a spinner where hype belongs.
  Future<String> celebrate() async {
    final ctx = _ref.read(coachContextProvider);
    final stats = _ref.read(lifetimeStatsProvider);
    final session = _ref.read(lastSessionProvider);
    if (ctx == null || session == null) return 'Session logged. Good work.';

    final offline = OfflineCoach.celebrate(
      volumeKg: session.totalVolume,
      sets: session.totalSets,
      minutes: session.duration.inMinutes,
      calories: session.caloriesBurned,
      streak: stats.currentStreak,
      hasPr: _ref.read(sessionPrsProvider(session)).isNotEmpty,
      name: ctx.profile.name,
    );

    final client = _ref.read(aiClientProvider);
    if (client is OfflineCoach) return offline;

    try {
      final reply = await client.complete(
        AiRequest(
          system: AiPrompts.postWorkout(ctx),
          messages: const [AiMessage.user('Write the message.')],
          maxTokens: 120,
          effort: AiEffort.low,
        ),
      );
      return reply.text.isEmpty ? offline : reply.text;
    } catch (_) {
      return offline;
    }
  }

  /// The line that goes into tomorrow's 6am notification.
  Future<String> dailyLine() async {
    final ctx = _ref.read(coachContextProvider);
    final stats = _ref.read(lifetimeStatsProvider);
    final planned = _ref.read(todaysRoutinesProvider);

    final offline = OfflineCoach.daily(
      seed: DateTime.now().difference(DateTime(DateTime.now().year)).inDays,
      streak: stats.currentStreak,
      plannedRoutine: planned.isEmpty ? null : planned.first.name,
    );
    if (ctx == null) return offline;

    final client = _ref.read(aiClientProvider);
    if (client is OfflineCoach) return offline;

    try {
      final reply = await client.complete(
        AiRequest(
          system: AiPrompts.dailyMotivation(ctx),
          messages: const [AiMessage.user('Write the line.')],
          maxTokens: 80,
          effort: AiEffort.low,
        ),
      );
      return reply.text.isEmpty ? offline : reply.text;
    } catch (_) {
      return offline;
    }
  }

  /// "What should I eat for X?" — streamed into the diet tab's sheet.
  Stream<String> mealIdeas(MealSlot slot) {
    final ctx = _ref.read(coachContextProvider);
    if (ctx == null) return const Stream.empty();
    return _ref
        .read(aiClientProvider)
        .stream(
          AiRequest(
            system: AiPrompts.mealSuggestion(ctx, slot),
            messages: const [AiMessage.user('Give me the options.')],
            maxTokens: 500,
          ),
        );
  }

  /// Critique of the saved split, streamed into the routines screen.
  Stream<String> reviewRoutines() {
    final ctx = _ref.read(coachContextProvider);
    if (ctx == null) return const Stream.empty();
    return _ref
        .read(aiClientProvider)
        .stream(
          AiRequest(
            system: AiPrompts.routineReview(ctx, _ref.read(routinesProvider)),
            messages: const [AiMessage.user('Review my split.')],
            maxTokens: 600,
            effort: AiEffort.high,
          ),
        );
  }
}

final coachOneShotProvider = Provider((ref) => CoachOneShot(ref));

/// The nudge on the home hero — always instant, always offline.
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
