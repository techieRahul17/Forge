import '../../core/utils/formatters.dart';
import '../../data/models/exercise.dart';
import '../../data/models/nutrition.dart';
import '../../data/models/progress.dart';
import '../../data/models/user_profile.dart';
import '../../data/models/workout.dart';

/// Everything the model is told about the athlete, in one place.
///
/// Keeping the snapshot separate from the prompt text means a new AI feature
/// only writes a new system prompt — the context assembly is already done.
class CoachContext {
  const CoachContext({
    required this.profile,
    required this.stats,
    this.today,
    this.lastSession,
    this.latestBody,
    this.prs = const [],
    this.plannedToday = const [],
  });

  final UserProfile profile;
  final LifetimeStats stats;
  final DietDay? today;
  final WorkoutSession? lastSession;
  final BodyLog? latestBody;
  final List<PersonalRecord> prs;
  final List<Routine> plannedToday;

  /// Compact, factual block appended to every prompt. Deliberately plain text
  /// rather than JSON — it reads better in the model's context and costs less.
  String toBriefing() {
    final b = StringBuffer()
      ..writeln('ATHLETE')
      ..writeln('- Name: ${profile.name}')
      ..writeln(
        '- Age ${profile.age}, ${profile.heightCm.round()} cm, '
        '${Fmt.dec1(profile.weightKg)} kg, BMI ${Fmt.dec1(profile.bmi)} (${profile.bmiBand})',
      )
      ..writeln('- Estimated body fat: ${Fmt.dec1(profile.estimatedBodyFat)}%')
      ..writeln('- Goal: ${profile.goal.label}; activity: ${profile.activity.label}')
      ..writeln('- Equipment available: ${profile.gear.summary}')
      ..writeln(
        '- Daily targets: ${profile.calorieTarget} kcal, '
        '${profile.proteinTargetG} g protein, ${profile.carbTargetG} g carbs, '
        '${profile.fatTargetG} g fat',
      );

    b
      ..writeln()
      ..writeln('TRAINING HISTORY')
      ..writeln(
        '- ${stats.totalWorkouts} sessions, ${Fmt.compact(stats.totalVolumeKg)} kg lifted total',
      )
      ..writeln('- ${Fmt.compact(stats.totalCaloriesBurned)} kcal burned in training')
      ..writeln('- Current streak: ${stats.currentStreak} days (best ${stats.longestStreak})');

    if (lastSession != null) {
      final s = lastSession!;
      b.writeln(
        '- Last session: ${s.title}, ${Fmt.int0(s.totalVolume)} kg across '
        '${s.totalSets} sets in ${s.duration.inMinutes} min',
      );
    }

    if (prs.isNotEmpty) {
      b.writeln(
        '- Recent PRs: ${prs.take(3).map((p) => '${p.exerciseName} ${Fmt.dec1(p.value)} kg').join(', ')}',
      );
    }

    if (plannedToday.isNotEmpty) {
      b.writeln('- Scheduled today: ${plannedToday.map((r) => r.name).join(', ')}');
    }

    if (today != null) {
      final d = today!;
      b
        ..writeln()
        ..writeln('TODAY SO FAR')
        ..writeln('- Eaten: ${Fmt.int0(d.kcal)} kcal of ${profile.calorieTarget}')
        ..writeln('- Protein: ${Fmt.grams(d.proteinG)} of ${profile.proteinTargetG} g')
        ..writeln('- Water: ${Fmt.water(d.waterMl)} of ${Fmt.water(profile.waterTargetMl)}');
    }

    if (latestBody != null) {
      b.writeln('- Last weigh-in: ${Fmt.weight(latestBody!.weightKg)} on ${latestBody!.dayKey}');
    }

    return b.toString();
  }
}

abstract final class AiPrompts {
  /// Shared preamble. Every prompt below builds on this so the coach's voice is
  /// the same whether it is writing a one-line hype message or a diet critique.
  static const _voice = '''
You are the FORGE coach — a knowledgeable strength and nutrition coach built
into the user's training app.

Voice: direct, warm, specific. You talk like a good coach at the gym, not a
wellness brochure. No emoji spam, no hedging, no "as an AI". Never open with
"Great question".

Rules:
- Use the athlete's real numbers. Generic advice is worse than no advice.
- One idea per message unless asked for a full plan.
- Only suggest exercises the athlete can do with the equipment listed.
- Never give medical diagnoses or prescribe treatment. If something sounds like
  an injury or a medical issue, say plainly that it needs a doctor or physio,
  then help with what you can (deloading, substitutions).
- Never recommend eating below 1200 kcal/day or losing more than ~1% of
  bodyweight per week.
''';

  /// Conversational coach on the AI tab.
  static String chat(CoachContext ctx) =>
      '''
$_voice

Answer the athlete's questions about their training, nutrition and progress.
Keep replies under 120 words unless they ask for a full program or plan.

${ctx.toBriefing()}
''';

  /// The message shown on the celebration screen right after a workout.
  static String postWorkout(CoachContext ctx) =>
      '''
$_voice

Write ONE short message (max 35 words) celebrating the session that just
finished. Reference a real number from it — volume, a PR, the streak. Earn the
praise; if the session was light, acknowledge that honestly and point forward.
Output the message only, no preamble, no quotes.

${ctx.toBriefing()}
''';

  /// The 6am push notification body.
  static String dailyMotivation(CoachContext ctx) =>
      '''
$_voice

Write ONE line (max 18 words) for this morning's notification. Make it about
today: what is scheduled, what streak is on the line, what target is close.
Output the line only.

${ctx.toBriefing()}
''';

  /// "What should I eat?" given what is left in the day's budget.
  static String mealSuggestion(CoachContext ctx, MealSlot slot) =>
      '''
$_voice

Suggest 3 options for ${slot.label.toLowerCase()} that fit what is left of the
athlete's calorie and protein budget for today. For each: name, rough portion,
and approximate kcal and protein. Prefer foods that are easy to find in India.
Keep it to a tight list — no intro paragraph.

${ctx.toBriefing()}
''';

  /// Critique of the user's saved routines.
  static String routineReview(CoachContext ctx, List<Routine> routines) {
    final plan = routines
        .map(
          (r) =>
              '- ${r.name} (${r.weekdays.length}x/week): '
              '${r.exercises.length} exercises, ${r.totalSets} sets',
        )
        .join('\n');
    return '''
$_voice

Review this training split against the athlete's goal. Call out the single
biggest weakness and give one concrete fix. Max 120 words.

CURRENT SPLIT
$plan

${ctx.toBriefing()}
''';
  }
}
