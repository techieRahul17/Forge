import '../../core/utils/formatters.dart';
import '../../data/models/nutrition.dart';
import 'ai_client.dart';
import 'coach_brain.dart';

/// The coach that always works.
///
/// FORGE has to be useful on a train with no signal and before anyone has
/// pasted an API key, so every AI surface falls back to this one. The thinking
/// is in [CoachBrain]; this wraps it as an [AiClient] and picks the one-line
/// messages shown around the app.
class OfflineCoach implements AiClient {
  const OfflineCoach();

  @override
  String get displayName => 'On your phone';

  @override
  bool get isConfigured => true;

  @override
  Future<AiReply> complete(AiRequest request) async => AiReply(_answer(request));

  /// Arrives in quick pieces so it reads like the streaming coach, but never
  /// makes anyone wait: a full reply takes under a second.
  @override
  Stream<String> stream(AiRequest request) async* {
    final words = _answer(request).split(' ');
    final step = (words.length / 30).ceil();
    for (var i = 0; i < words.length; i += step) {
      final end = i + step < words.length ? i + step : words.length;
      yield '${words.sublist(i, end).join(' ')}${end < words.length ? ' ' : ''}';
      await Future<void>.delayed(const Duration(milliseconds: 22));
    }
  }

  static String _answer(AiRequest r) {
    final c = r.context;
    final asked = [
      for (final m in r.messages)
        if (m.role == 'user') m.text,
    ];
    final question = asked.isEmpty ? '' : asked.last;
    return switch (r.task) {
      AiTask.chat => CoachBrain.answer(
        question,
        c,
        previous: asked.length > 1 ? asked[asked.length - 2] : '',
      ),
      AiTask.meal => CoachBrain.meal(_slot(question), c),
      AiTask.splitReview => CoachBrain.splitReview(c),
      AiTask.celebrate => celebrate(
        volumeKg: c.lastSession?.totalVolume ?? 0,
        sets: c.lastSession?.totalSets ?? 0,
        minutes: c.lastSession?.duration.inMinutes ?? 0,
        calories: c.lastSession?.caloriesBurned ?? 0,
        streak: c.stats.currentStreak,
        hasPr: c.prs.isNotEmpty,
        name: c.profile.name,
      ),
      AiTask.daily => daily(
        seed: c.now.difference(DateTime(c.now.year)).inDays,
        streak: c.stats.currentStreak,
        plannedRoutine: c.plannedToday.firstOrNull?.name,
      ),
    };
  }

  static MealSlot _slot(String question) => MealSlot.values.firstWhere(
    (s) => question.toLowerCase().contains(s.name),
    orElse: () => MealSlot.snack,
  );

  // ---- Deterministic message pickers used by the UI ----

  /// The post-workout line, chosen from what actually happened in the session.
  static String celebrate({
    required double volumeKg,
    required int sets,
    required int minutes,
    required double calories,
    required int streak,
    required bool hasPr,
    required String name,
  }) {
    if (hasPr) {
      return 'New personal record, $name. That number did not exist an hour ago and now it is yours.';
    }
    if (streak >= 7) {
      return '$streak days straight. ${Fmt.int0(volumeKg)} kg today. '
          'Consistency like this is what changes a body.';
    }
    if (volumeKg <= 0) {
      return '$sets sets in $minutes minutes with nothing but bodyweight. '
          '${Fmt.int0(calories)} kcal burned. That counts exactly as much as the gym.';
    }
    if (volumeKg >= 10000) {
      return '${Fmt.compact(volumeKg)} kg moved in $minutes minutes. '
          'That is a serious session. Go eat.';
    }
    if (sets <= 8) {
      return 'Short session, still logged. ${Fmt.int0(calories)} kcal burned. '
          'Showing up on the bad days is the whole game.';
    }
    return '$sets sets, ${Fmt.int0(volumeKg)} kg, ${Fmt.int0(calories)} kcal. '
        'Banked. Tomorrow you go again.';
  }

  /// The morning line. [seed] is normally the day-of-year so it stays stable
  /// for a whole day but rotates over time.
  static String daily({required int seed, required int streak, required String? plannedRoutine}) {
    if (plannedRoutine != null) {
      final lines = [
        '$plannedRoutine today. The bar does not care how you feel.',
        'Scheduled: $plannedRoutine. 60 minutes. That is all today asks.',
        '$plannedRoutine is on the board. Show up and the rest is easy.',
      ];
      return lines[seed % lines.length];
    }
    if (streak >= 3) {
      return 'Streak at $streak. Do not break it today.';
    }
    const lines = [
      'No session scheduled. Walk, stretch, eat well. Recovery is training.',
      'Rest day. Hit your protein and your sleep; that is where the progress lands.',
      'Nothing on the board today. Fuel properly and come back sharper.',
    ];
    return lines[seed % lines.length];
  }

  /// Small nudge shown on the home hero based on how the day is going.
  static String nudge({
    required double kcalEaten,
    required int kcalTarget,
    required double proteinEaten,
    required int proteinTarget,
    required bool trainedToday,
    required int hour,
  }) {
    final proteinPct = proteinTarget == 0 ? 1.0 : proteinEaten / proteinTarget;
    final kcalPct = kcalTarget == 0 ? 1.0 : kcalEaten / kcalTarget;

    if (hour >= 20 && proteinPct < 0.7) {
      return 'Protein is short with the day nearly over. Curd, whey or eggs. Pick one.';
    }
    if (hour >= 19 && !trainedToday) {
      return 'No session logged yet. Even 20 minutes counts more than zero.';
    }
    if (kcalPct > 1.15) {
      return 'Over target today. Not a disaster, just make tomorrow clean.';
    }
    if (trainedToday && proteinPct >= 0.9) {
      return 'Trained and fed. This is exactly what a good day looks like.';
    }
    if (hour < 11) {
      return 'Early. Get the first meal right and the rest of the day follows.';
    }
    return 'On track. Keep the small decisions boring and the results take care of themselves.';
  }
}
