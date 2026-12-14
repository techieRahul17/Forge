import 'dart:math' as math;

import '../../core/utils/date_x.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/activity.dart';
import '../../data/models/exercise.dart';
import '../../data/models/health_day.dart';
import '../../data/models/home_workout.dart';
import '../../data/models/nutrition.dart';
import '../../data/models/progress.dart';
import '../../data/models/user_profile.dart';
import '../../data/models/workout.dart';
import '../../data/seed/exercise_seed.dart';

/// Best set of one exercise in one session.
class LiftPoint {
  const LiftPoint(this.at, this.weightKg, this.reps, this.oneRepMax);

  final DateTime at;
  final double weightKg;
  final int reps;
  final double oneRepMax;
}

/// How one lift has moved over the last couple of months, oldest first.
class LiftTrend {
  const LiftTrend(this.exercise, this.points);

  final Exercise exercise;
  final List<LiftPoint> points;

  LiftPoint get last => points.last;
  LiftPoint get best => points.reduce((a, b) => b.oneRepMax > a.oneRepMax ? b : a);
  int get weeks => last.at.difference(points.first.at).inDays ~/ 7;

  /// Sessions in a row without beating the best before them.
  int get sinceBest => points.length - 1 - points.indexOf(best);

  /// Three sessions over two weeks with nothing new. Less than that is noise.
  bool get stalled => sinceBest >= 3 && last.at.difference(best.at).inDays >= 14;

  double get change => last.oneRepMax - points.first.oneRepMax;
}

/// A plan the athlete is part-way through.
typedef PlanProgress = ({HomePlan plan, int done, int next});

/// Everything the coach knows about the athlete, in one place.
///
/// Both coaches read this: the on-device one uses the numbers directly, the
/// cloud one gets [toBriefing].
class CoachContext {
  const CoachContext({
    required this.profile,
    required this.stats,
    required this.now,
    this.today,
    this.week = const [],
    this.sessions = const [],
    this.routines = const [],
    this.body = const [],
    this.prs = const [],
    this.health,
    this.plan,
  });

  final UserProfile profile;
  final LifetimeStats stats;
  final DateTime now;
  final DietDay? today;

  /// Food logged over the last seven days, today included.
  final List<DietDay> week;

  /// Finished workouts, newest first.
  final List<WorkoutSession> sessions;
  final List<Routine> routines;

  /// Weigh-ins, oldest first.
  final List<BodyLog> body;

  /// Records set in the last workout.
  final List<PersonalRecord> prs;
  final HealthDay? health;
  final PlanProgress? plan;

  // ---------------------------------------------------------------- derived

  WorkoutSession? get lastSession => sessions.firstOrNull;
  bool get trainedToday => sessions.any((s) => s.startedAt.isSameDay(now));
  int? get daysSinceLast => lastSession == null
      ? null
      : now.startOfDay.difference(lastSession!.startedAt.startOfDay).inDays;

  List<Routine> get plannedToday => [
    for (final r in routines)
      if (r.weekdays.contains(now.weekday)) r,
  ];

  /// The next scheduled workout after today, and how many days away it is.
  (Routine, int)? get nextPlanned {
    for (var d = 1; d <= 7; d++) {
      final weekday = (now.weekday - 1 + d) % 7 + 1;
      for (final r in routines) {
        if (r.weekdays.contains(weekday)) return (r, d);
      }
    }
    return null;
  }

  List<WorkoutSession> sessionsWithin(int days) {
    final from = now.startOfDay.subtract(Duration(days: days - 1));
    return [
      for (final s in sessions)
        if (!s.startedAt.isBefore(from)) s,
    ];
  }

  /// Completed sets per muscle group over the last [days] days.
  Map<MuscleGroup, int> setsByMuscle({int days = 7}) {
    final out = {for (final g in trainable) g: 0};
    for (final s in sessionsWithin(days)) {
      for (final l in s.logs) {
        final g = ExerciseSeed.byId(l.exerciseId)?.group;
        if (g != null && out.containsKey(g)) out[g] = out[g]! + l.completedSets;
      }
    }
    return out;
  }

  /// "5.20 km in 29:38, 5:42 per km, 31 m climbed"
  static String describe(ActivitySummary a) => [
    a.distanceM < 10
        ? Fmt.clock(a.movingSec)
        : '${Fmt.km(a.distanceM)} km in ${Fmt.clock(a.movingSec)}, '
              '${a.type.onWheels ? '${Fmt.kmh(a.speed)} km/h' : '${Fmt.pace(a.secondsPerKm)} per km'}',
    if (a.climbM >= 10) '${a.climbM.round()} m climbed',
  ].join(', ');

  static const trainable = [
    MuscleGroup.chest,
    MuscleGroup.back,
    MuscleGroup.legs,
    MuscleGroup.shoulders,
    MuscleGroup.arms,
    MuscleGroup.core,
  ];

  int get kcalEaten => (today?.kcal ?? 0).round();
  int get proteinEaten => (today?.proteinG ?? 0).round();
  int get kcalLeft => profile.calorieTarget - kcalEaten;
  int get proteinLeft => math.max(0, profile.proteinTargetG - proteinEaten);

  /// Average protein on days that were logged, or null with too few of them.
  int? get averageProtein {
    final logged = week.where((d) => d.entries.isNotEmpty && d.dayKey != now.dayKey).toList();
    if (logged.length < 2) return null;
    return (logged.fold(0.0, (v, d) => v + d.proteinG) / logged.length).round();
  }

  /// Weight change per week from a straight line through the last month, so one
  /// salty dinner does not read as a trend. Null with under ten days of data.
  double? get weightPerWeek {
    final from = now.startOfDay.subtract(const Duration(days: 35));
    final points = [
      for (final b in body)
        if (!b.date.isBefore(from)) (b.date.difference(from).inDays.toDouble(), b.weightKg),
    ];
    if (points.length < 3 || points.last.$1 - points.first.$1 < 10) return null;
    final mx = points.fold(0.0, (v, p) => v + p.$1) / points.length;
    final my = points.fold(0.0, (v, p) => v + p.$2) / points.length;
    var top = 0.0, bottom = 0.0;
    for (final (x, y) in points) {
      top += (x - mx) * (y - my);
      bottom += (x - mx) * (x - mx);
    }
    return bottom == 0 ? null : top / bottom * 7;
  }

  /// Weighted lifts only: a push-up has no one-rep max to follow.
  LiftTrend? trend(String exerciseId) {
    final exercise = ExerciseSeed.byId(exerciseId);
    if (exercise == null) return null;
    final from = now.subtract(const Duration(days: 70));
    final points = <LiftPoint>[];
    for (final s in sessions.reversed) {
      if (s.startedAt.isBefore(from)) continue;
      SetLog? top;
      for (final l in s.logs.where((l) => l.exerciseId == exerciseId)) {
        for (final set in l.sets.where((x) => x.done && x.weightKg > 0)) {
          if (top == null || set.estimated1RM > top.estimated1RM) top = set;
        }
      }
      if (top != null) {
        points.add(LiftPoint(s.startedAt, top.weightKg, top.reps, top.estimated1RM));
      }
    }
    return points.isEmpty ? null : LiftTrend(exercise, points);
  }

  /// Lifts done at least twice recently, most often first.
  List<LiftTrend> get trends {
    final ids = <String>{
      for (final s in sessionsWithin(70))
        for (final l in s.logs) l.exerciseId,
    };
    return [
      for (final id in ids)
        if (trend(id) case final LiftTrend t when t.points.length >= 2) t,
    ]..sort((a, b) => b.points.length.compareTo(a.points.length));
  }

  // --------------------------------------------------------------- briefing

  /// Compact, factual block for the cloud model. Plain text rather than JSON:
  /// it reads better in context and costs fewer tokens.
  ///
  /// The date is here but not the time, so follow-up questions send the same
  /// bytes and reuse the prompt cache.
  String toBriefing() {
    final p = profile;
    final b = StringBuffer()
      ..writeln('ATHLETE')
      ..writeln('- Name: ${p.name}')
      ..writeln(
        '- ${p.sex.name}, age ${p.age}, ${p.heightCm.round()} cm, ${Fmt.dec1(p.weightKg)} kg, '
        'about ${Fmt.dec1(p.estimatedBodyFat)}% body fat'
        '${p.bodyFatPct == null ? ' (estimated from BMI)' : ''}',
      )
      ..writeln('- Goal: ${p.goal.label}. Activity: ${p.activity.label}')
      ..writeln('- Equipment: ${p.gear.summary}')
      ..writeln('- Wants to train ${p.weeklyWorkoutTarget} days a week')
      ..writeln(
        '- Daily targets: ${p.calorieTarget} kcal, ${p.proteinTargetG} g protein, '
        '${p.carbTargetG} g carbs, ${p.fatTargetG} g fat',
      );
    if (p.targetWeightKg case final t?) b.writeln('- Target weight: ${Fmt.dec1(t)} kg');
    if (weightPerWeek case final w?) {
      b.writeln('- Weight trend: ${Fmt.signed(w, decimals: 1)} kg per week');
    }

    b
      ..writeln()
      ..writeln('TRAINING')
      ..writeln(
        '- ${stats.totalWorkouts} workouts in total, streak ${stats.currentStreak} days '
        '(best ${stats.longestStreak})',
      )
      ..writeln('- Last 7 days: ${sessionsWithin(7).length} workouts')
      ..writeln(
        '- Sets per muscle, last 7 days: '
        '${setsByMuscle().entries.map((e) => '${e.key.label} ${e.value}').join(', ')}',
      );
    for (final s in sessions.take(5)) {
      if (s.activity case final a?) {
        b.writeln('- ${s.startedAt.dayKey} ${s.title}: ${describe(a)}');
        continue;
      }
      b.writeln(
        '- ${s.startedAt.dayKey} ${s.title}: ${s.totalSets} sets, ${Fmt.int0(s.totalVolume)} kg, '
        '${s.duration.inMinutes} min${s.heart == null ? '' : ', average ${s.heart!.avg} bpm'}',
      );
    }
    for (final t in trends.take(6)) {
      b.writeln(
        '- ${t.exercise.name}: last ${Fmt.dec1(t.last.weightKg)} kg x ${t.last.reps}, '
        'estimated 1RM ${Fmt.dec1(t.last.oneRepMax)} kg, '
        '${Fmt.signed(t.change)} kg over ${t.points.length} sessions'
        '${t.stalled ? ', STALLED' : ''}',
      );
    }
    if (prs.isNotEmpty) {
      b.writeln(
        '- Records in the last workout: '
        '${prs.take(3).map((r) => '${r.exerciseName} ${Fmt.dec1(r.value)} kg').join(', ')}',
      );
    }
    for (final r in routines) {
      final days = r.weekdays.isEmpty
          ? 'not scheduled'
          : r.weekdays.map(Dates.weekdayLabel).join(', ');
      b.writeln(
        '- Routine "${r.name}" (id ${r.id}), $days: '
        '${r.exercises.map((e) => '${ExerciseSeed.byId(e.exerciseId)?.name ?? e.exerciseId} '
            '${e.sets}x${e.workSec > 0 ? '${e.workSec}s' : e.reps}').join('; ')}',
      );
    }
    if (plan case final x?) {
      b.writeln(
        '- Following the plan "${x.plan.name}": ${x.done} of ${x.plan.total} sessions done',
      );
    }

    b
      ..writeln()
      ..writeln('TODAY, ${Dates.weekdayLabel(now.weekday)} ${now.dayKey}')
      ..writeln('- Trained today: ${trainedToday ? 'yes' : 'no'}')
      ..writeln(
        '- Scheduled: ${plannedToday.isEmpty ? 'nothing' : plannedToday.map((r) => r.name).join(', ')}',
      )
      ..writeln(
        '- Eaten: $kcalEaten kcal, $proteinEaten g protein. '
        'Water: ${Fmt.water(today?.waterMl ?? 0)} of ${Fmt.water(p.waterTargetMl)}',
      );
    if (averageProtein case final a?) b.writeln('- Average protein on logged days: $a g');
    if (health case final h? when !h.isEmpty) {
      b.writeln(
        '- From watch or phone: ${[if (h.sleepLabel case final s?) 'slept $s', if (h.steps case final s?) '${Fmt.int0(s)} steps', if (h.restingBpm case final r?) 'resting heart rate $r'].join(', ')}',
      );
    }
    return b.toString();
  }
}
