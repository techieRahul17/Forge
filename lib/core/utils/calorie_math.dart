import '../../data/models/exercise.dart';
import '../../data/models/workout.dart';
import '../../data/seed/exercise_seed.dart';

/// Energy-expenditure estimates for training.
///
/// Resistance work uses time-under-load derived from actual completed sets, not
/// the wall-clock session length, so scrolling your phone between sets does not
/// inflate the burn. Cardio uses logged minutes directly.
abstract final class CalorieMath {
  /// kcal burned per minute at a given MET and bodyweight.
  static double kcalPerMinute(double met, double bodyWeightKg) =>
      met * 3.5 * bodyWeightKg / 200;

  /// Assumed seconds of actual effort per resistance set.
  static const secondsPerSet = 45;

  static double forExerciseLog(
    ExerciseLog log,
    double bodyWeightKg, {
    Exercise? exercise,
  }) {
    final ex = exercise ?? ExerciseSeed.byId(log.exerciseId);
    if (ex == null) return 0;

    if (ex.isCardio) {
      return kcalPerMinute(ex.met, bodyWeightKg) * log.durationMin;
    }

    final workMinutes = log.completedSets * secondsPerSet / 60;
    // Rest periods still burn above baseline — count them at ~1.6 MET.
    final restMinutes = log.completedSets * 1.2;
    return kcalPerMinute(ex.met, bodyWeightKg) * workMinutes +
        kcalPerMinute(1.6, bodyWeightKg) * restMinutes;
  }

  static double forSession(WorkoutSession session, double bodyWeightKg) =>
      session.logs.fold(0.0, (sum, l) => sum + forExerciseLog(l, bodyWeightKg));

  /// Live estimate for the in-progress workout header.
  static double forRoutinePreview(Routine routine, double bodyWeightKg) {
    var total = 0.0;
    for (final re in routine.exercises) {
      final ex = ExerciseSeed.byId(re.exerciseId);
      if (ex == null) continue;
      if (ex.isCardio) {
        total += kcalPerMinute(ex.met, bodyWeightKg) * re.durationMin;
      } else {
        final work = re.sets * secondsPerSet / 60;
        total += kcalPerMinute(ex.met, bodyWeightKg) * work +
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
  }) =>
      kcalEaten - (tdee + workoutBurn);

  /// A 7,700 kcal deficit is roughly one kilogram of fat.
  static double kgFromKcal(double kcal) => kcal / 7700;
}
