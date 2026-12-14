import '../../data/models/exercise.dart';
import '../../data/models/heart.dart';
import '../../data/models/user_profile.dart';
import '../../data/models/workout.dart';
import '../../data/seed/exercise_seed.dart';

/// Energy-expenditure estimates for training.
///
/// Resistance work uses time-under-load derived from actual completed sets, not
/// the wall-clock session length, so scrolling your phone between sets does not
/// inflate the burn. Cardio uses logged minutes directly.
abstract final class CalorieMath {
  /// kcal burned per minute at a given MET and bodyweight.
  static double kcalPerMinute(double met, double bodyWeightKg) => met * 3.5 * bodyWeightKg / 200;

  /// Assumed seconds of actual effort per resistance set.
  static const secondsPerSet = 45;

  static double forExerciseLog(ExerciseLog log, double bodyWeightKg, {Exercise? exercise}) {
    final ex = exercise ?? ExerciseSeed.byId(log.exerciseId);
    if (ex == null) return 0;

    if (ex.isCardio && log.workSec == 0) {
      return kcalPerMinute(ex.met, bodyWeightKg) * log.durationMin;
    }

    final workMinutes = log.completedSets * (log.workSec > 0 ? log.workSec : secondsPerSet) / 60;
    // Rest periods still burn above baseline — count them at ~1.6 MET.
    final restMinutes = log.completedSets * (log.restSec ?? 72) / 60;
    return kcalPerMinute(ex.met, bodyWeightKg) * workMinutes +
        kcalPerMinute(1.6, bodyWeightKg) * restMinutes;
  }

  static double forSession(WorkoutSession session, double bodyWeightKg) =>
      session.activity?.kcal ??
      session.logs.fold(0.0, (sum, l) => sum + forExerciseLog(l, bodyWeightKg));

  /// kcal per minute from heart rate (Keytel et al., 2005), or null below the
  /// effort it was measured at, where it stops meaning anything.
  static double? kcalPerMinuteFromHeart(int bpm, UserProfile p) {
    if (bpm < 90) return null;
    final male = -55.0969 + 0.6309 * bpm + 0.1988 * p.weightKg + 0.2017 * p.age;
    final female = -20.4022 + 0.4472 * bpm - 0.1263 * p.weightKg + 0.074 * p.age;
    final kj = switch (p.sex) {
      Sex.male => male,
      Sex.female => female,
      Sex.other => (male + female) / 2,
    };
    return kj <= 0 ? null : kj / 4.184;
  }

  /// Uses the heart-rate record when it covers most of the session, and falls
  /// back to the set-by-set estimate otherwise.
  static double bestForSession(WorkoutSession session, UserProfile? profile) {
    final weight = profile?.weightKg ?? 75;
    final estimate = forSession(session, weight);
    final HeartSummary? heart = session.heart;
    if (heart == null || profile == null || heart.kcal <= 0) return estimate;
    // A run with long stops is mostly not a run, so judge it by moving time.
    final total = session.activity?.movingSec ?? session.duration.inSeconds;
    return total > 0 && heart.seconds / total >= 0.6 ? heart.kcal : estimate;
  }

  /// Live estimate for the in-progress workout header.
  static double forRoutinePreview(Routine routine, double bodyWeightKg) {
    var total = 0.0;
    for (final re in routine.exercises) {
      final ex = ExerciseSeed.byId(re.exerciseId);
      if (ex == null) continue;
      if (ex.isCardio && re.workSec == 0) {
        total += kcalPerMinute(ex.met, bodyWeightKg) * re.durationMin;
      } else {
        final work = re.sets * (re.workSec > 0 ? re.workSec : secondsPerSet) / 60;
        total +=
            kcalPerMinute(ex.met, bodyWeightKg) * work +
            kcalPerMinute(1.6, bodyWeightKg) * (re.sets * re.restSec / 60);
      }
    }
    return total;
  }

  /// Net daily energy balance: eaten - (maintenance + training burn).
  /// Negative means a deficit.
  static double energyBalance({
    required double kcalEaten,
    required double tdee,
    required double workoutBurn,
  }) => kcalEaten - (tdee + workoutBurn);

  /// A 7,700 kcal deficit is roughly one kilogram of fat.
  static double kgFromKcal(double kcal) => kcal / 7700;
}
