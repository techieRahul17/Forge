import 'dart:math' as math;

import '../../core/utils/formatters.dart';
import 'ai_client.dart';
import 'ai_prompts.dart';

/// The coach that always works.
///
/// FORGE must motivate on a train with no signal and before anyone has pasted
/// an API key, so every AI surface falls back to this rule engine. It reads the
/// same [CoachContext] the cloud model gets and picks a line from the athlete's
/// real numbers — deterministic per day, so the message does not flicker on
/// every rebuild.
class OfflineCoach implements AiClient {
  const OfflineCoach();

  @override
  String get displayName => 'Offline coach';

  @override
  bool get isConfigured => true;

  @override
  Future<AiReply> complete(AiRequest request) async =>
      AiReply(_answer(request));

  @override
  Stream<String> stream(AiRequest request) async* {
    // Typewriter effect so the offline path feels like the streaming one.
    final text = _answer(request);
    for (final word in text.split(' ')) {
      await Future<void>.delayed(const Duration(milliseconds: 28));
      yield '$word ';
    }
  }

  String _answer(AiRequest request) {
    final q = request.messages.isEmpty ? '' : request.messages.last.text.toLowerCase();
    final facts = _Facts.parse(request.system);

    if (q.contains('protein')) {
      return 'You are at ${facts.proteinEaten} g of a ${facts.proteinTarget} g target. '
          'Two of the fastest gaps to close: 150 g paneer (~27 g) or a scoop of whey (~24 g). '
          'Hit protein first, then worry about the rest of the day.';
    }
    if (q.contains('what should i eat') || q.contains('meal') || q.contains('dinner')) {
      return 'You have roughly ${facts.kcalLeft} kcal left today. '
          'A bowl of dal with two rotis and a side of curd lands near 450 kcal with 20 g protein. '
          'If you trained hard, add rice; if you did not, add salad instead.';
    }
    if (q.contains('sore') || q.contains('rest') || q.contains('tired')) {
      return 'Soreness is not damage, but fatigue is real. Keep the session, cut the top set, '
          'and stop two reps short of failure. A light day still protects your streak.';
    }
    if (q.contains('plateau') || q.contains('stuck')) {
      return 'Plateaus are usually recovery, not programming. Before changing the split, '
          'check three days of sleep and whether protein has been under target. Fix those first.';
    }
    if (q.contains('lose') || q.contains('fat') || q.contains('cut')) {
      return 'Fat loss is a calorie problem solved by consistency, not intensity. '
          'Stay near ${facts.kcalTarget} kcal, keep protein at ${facts.proteinTarget} g, '
          'and keep lifting heavy so what you lose is fat, not muscle.';
    }

    return 'Set an API key in Settings and I can answer this properly. '
        'Until then: you are ${facts.streak} days into a streak and '
        '${Fmt.compact(facts.volume)} kg deep into your lifetime total. Keep going.';
  }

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
    if (volumeKg >= 10000) {
      return '${Fmt.compact(volumeKg)} kg moved in $minutes minutes. '
          'That is a serious session — go eat.';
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
      'No session scheduled. Walk, stretch, eat well — recovery is training.',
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
      return 'Protein is short with the day nearly over. Curd, whey or eggs — pick one.';
    }
    if (hour >= 19 && !trainedToday) {
      return 'No session logged yet. Even 20 minutes counts more than zero.';
    }
    if (kcalPct > 1.15) {
      return 'Over target today. Not a disaster — just make tomorrow clean.';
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

/// Pulls the handful of numbers the offline replies need back out of the
/// briefing text, so [OfflineCoach] can share the exact prompt the cloud client
/// receives instead of needing its own plumbing.
class _Facts {
  const _Facts({
    required this.kcalTarget,
    required this.kcalEaten,
    required this.proteinTarget,
    required this.proteinEaten,
    required this.streak,
    required this.volume,
  });

  final int kcalTarget;
  final int kcalEaten;
  final int proteinTarget;
  final int proteinEaten;
  final int streak;
  final double volume;

  int get kcalLeft => math.max(0, kcalTarget - kcalEaten);

  static int _int(String source, RegExp re) {
    final m = re.firstMatch(source);
    if (m == null) return 0;
    return int.tryParse(m.group(1)!.replaceAll(',', '')) ?? 0;
  }

  factory _Facts.parse(String system) => _Facts(
        kcalTarget: _int(system, RegExp(r'Daily targets: ([\d,]+) kcal')),
        kcalEaten: _int(system, RegExp(r'Eaten: ([\d,]+) kcal')),
        proteinTarget: _int(system, RegExp(r'([\d,]+) g protein')),
        proteinEaten: _int(system, RegExp(r'Protein: ([\d,]+) g')),
        streak: _int(system, RegExp(r'Current streak: (\d+) days')),
        volume: _int(system, RegExp(r'sessions, ([\d,]+)')).toDouble(),
      );
}
