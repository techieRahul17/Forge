import 'dart:math' as math;

import '../../core/utils/date_x.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/exercise.dart';
import '../../data/models/exercise_guide.dart';
import '../../data/models/heart.dart';
import '../../data/models/home_workout.dart';
import '../../data/models/nutrition.dart';
import '../../data/models/user_profile.dart';
import '../../data/models/workout.dart';
import '../../data/seed/exercise_guide_seed.dart';
import '../../data/seed/exercise_seed.dart';
import '../../data/seed/food_seed.dart';
import '../../data/seed/home_workout_seed.dart';
import '../training/routine_adapter.dart';
import 'coach_context.dart';

/// The coach that runs on the phone: no key, no signal, no waiting.
///
/// It recognises the questions people actually ask a coach and answers each
/// from the athlete's own logs. When it does not understand, it says what it
/// can do rather than guessing. Replies use the same markup as the cloud
/// coach, so the screen treats both alike.
abstract final class CoachBrain {
  static String answer(String question, CoachContext c, {String previous = ''}) {
    final q = _norm(question);
    final reply = _route(q, c);
    if (reply != null) return reply;
    // "And my back?" only makes sense next to the question before it.
    if (previous.isNotEmpty && q.split(' ').length <= 6) {
      final both = _route('$q ${_norm(previous)}', c);
      if (both != null) return both;
    }
    return _lost(c);
  }

  static String _norm(String s) => s
      .toLowerCase()
      .replaceAll(RegExp(r"[’']"), '')
      .replaceAll(RegExp(r'[^a-z0-9%.]+'), ' ')
      .replaceAll(RegExp(r'\.(?!\d)'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static bool _has(String q, String pattern) => RegExp('\\b(?:$pattern)\\b').hasMatch(q);

  static String? _route(String q, CoachContext c) {
    // Safety first, whatever else the sentence contains.
    if (_has(
      q,
      'chest pain|pain in my chest|cant breathe|trouble breathing|short(ness)? of breath|'
      'faint(ed|ing)?|passed out|blacked out',
    )) {
      return 'Stop training now and get medical help. Chest pain, fainting or trouble breathing '
          'needs a doctor today, and emergency services if it is happening right now.\n\n'
          'Your workouts will still be here afterwards.';
    }
    if (_has(
      q,
      'starv(e|ing) myself|stop eating|make myself (sick|throw up)|purg(e|ing)|hate my body|'
      'punish myself|not eat(ing)? (for|anything)',
    )) {
      return 'That sounds hard, and it matters more than any target in this app.\n\n'
          'Please talk to a doctor or someone you trust about it. Until then, eat regular meals '
          'and leave the numbers alone. Rest counts as looking after yourself too.';
    }
    if (_has(
      q,
      r'pain(ful)?|hurts?|hurting|injur\w*|sprain\w*|torn|tore|swollen|numb\w*|dizzy|tweaked|'
      'pulled (a|my)',
    )) {
      return _pain(q, c);
    }

    if (_has(
      q,
      'my (last |first )?(runs?|rides?|walks?|hikes?)|running|jogging|jog|go for a (run|walk|ride|jog)|pace|5 ?k|10 ?k|'
      'half marathon|marathon|strava|gps|outdoors?|run (faster|further|longer)|start(ing)? to run|'
      'cycling|bike ride',
    )) {
      return _outings(c);
    }

    final exercise = _exerciseIn(q, c);
    final muscle = _muscleIn(q);

    if (_has(q, 'plateau\\w*|stuck|stall\\w*|not (getting )?(stronger|progressing|improving)')) {
      return _plateau(exercise, c);
    }
    if (exercise != null &&
        _has(q, 'instead|alternative\\w*|swap|replace|substitute|without|cant do')) {
      return _swap(exercise, c);
    }
    if (exercise != null && _has(q, 'how (do|to|should)|form|technique|teach|properly|correctly')) {
      return _form(exercise);
    }
    if (exercise != null && _has(q, 'max|pr|best|record|how much|progress|history|how (is|are)')) {
      return _lift(exercise, c);
    }

    if (_has(q, r"motivat\w*|lazy|dont feel like|cant be bothered|give up|quit")) {
      return _motivate(c);
    }
    if (_has(q, 'protein')) return _protein(q, c);
    if (_has(q, 'eat|meal|food|breakfast|lunch|dinner|snack|hungry|cook|calories? left|macros?')) {
      return meal(_slotIn(q, c.now), c);
    }
    if (_has(q, 'water|hydrat\\w*|drink')) return _water(c);

    if (_wantsWorkout(q)) return _findWorkout(q, muscle, c);

    if (_has(q, 'heart ?rate|bpm|zones?|pulse')) return _heart(c);
    if (_has(
      q,
      'sore|soreness|doms|tired|exhausted|recover\\w*|rest day|deload|sleep|slept|overtrain\\w*',
    )) {
      return _recovery(c);
    }

    if (_has(q, 'split|routines?|my (plan|program|programme|schedule)') &&
        _has(q, 'review|good|ok|okay|enough|balanced?|missing|weak\\w*|think')) {
      return splitReview(c);
    }
    if (muscle != null) return _muscle(muscle, c);
    if (_has(q, 'balanced?|neglect\\w*|weak(est)?|lagging|muscles?')) return _balance(c);

    if (_has(
      q,
      'today|now|next (workout|session)|should i (train|work ?out|lift)|what should i do|tomorrow',
    )) {
      return _today(c);
    }
    if (_has(q, 'lose|losing|fat|cut(ting)?|weight|bulk\\w*|gain(ing)?|lean|belly|abs')) {
      return _weight(q, c);
    }
    if (_has(
      q,
      'how (am i|have i|did i)|(this|my) week|progress|summary|doing|stats|review|streak|on track',
    )) {
      return _week(c);
    }
    for (final (pattern, text) in _knowledge) {
      if (_has(q, pattern)) return text(c);
    }
    if (exercise != null) return _form(exercise);
    if (_has(q, 'hi|hello|hey|yo|good (morning|evening|afternoon)')) return _today(c);
    if (_has(q, 'thanks?|thank you|cheers|great|ok|okay|nice|cool')) {
      return 'Any time. Go and do the work.${_ask('What should I do today?')}';
    }
    return null;
  }

  // ------------------------------------------------------------ understanding

  static String _ask(String q) => '\n[[ask:$q]]';

  static const _muscles = <(String, MuscleGroup)>[
    ('chest|pecs?', MuscleGroup.chest),
    ('legs?|quads?|glutes?|hamstrings?|calf|calves|thighs?|butt|lower body', MuscleGroup.legs),
    ('shoulders?|delts?', MuscleGroup.shoulders),
    ('arms?|biceps?|triceps?|forearms?', MuscleGroup.arms),
    ('core|abs|abdominals?|obliques?|stomach', MuscleGroup.core),
    ('back|lats?|traps?', MuscleGroup.back),
  ];

  static MuscleGroup? _muscleIn(String q) {
    for (final (pattern, g) in _muscles) {
      if (_has(q, pattern)) return g;
    }
    return null;
  }

  /// Gym shorthand, most likely meaning first.
  static const _shorthand = <(String, List<String>)>[
    ('bench( press)?', ['bench_press', 'incline_db_press', 'db_floor_press', 'band_chest_press']),
    ('squats?', ['back_squat', 'db_goblet_squat', 'kb_goblet_squat', 'band_squat', 'air_squat']),
    ('dead ?lifts?', ['deadlift', 'rdl', 'db_rdl', 'kb_deadlift', 'band_rdl']),
    (
      'ohp|(overhead|shoulder|military) press',
      ['ohp', 'db_shoulder_press', 'kb_press', 'band_shoulder_press', 'pike_pushup'],
    ),
    ('rows?|rowing', ['barbell_row', 'seated_row', 'db_row', 'kb_row', 'band_row', 'table_row']),
    ('pull ?ups?', ['pullup']),
    ('chin ?ups?', ['chin_up']),
    ('push ?ups?|press ?ups?', ['pushup']),
    ('curls?', ['barbell_curl', 'hammer_curl', 'band_curl']),
    ('lunges?', ['walking_lunge', 'reverse_lunge']),
    ('dips?', ['chair_dip']),
    ('burpees?', ['burpee']),
    ('planks?', ['plank']),
    ('crunch(es)?|sit ?ups?', ['crunch']),
    ('swings?', ['kb_swing']),
  ];

  static Exercise? _exerciseIn(String q, CoachContext c) {
    Exercise? named;
    for (final e in ExerciseSeed.all) {
      final name = _norm(e.name);
      if (_has(q, '${RegExp.escape(name)}s?') && name.length > (named?.name.length ?? 0)) {
        named = e;
      }
    }
    if (named != null) return named;
    for (final (pattern, ids) in _shorthand) {
      if (!_has(q, pattern)) continue;
      // The version they actually do beats the textbook one.
      final logged = [
        for (final id in ids)
          if (c.sessions.any((s) => s.logs.any((l) => l.exerciseId == id))) id,
      ];
      final id =
          logged.firstOrNull ??
          ids
              .where((id) => ExerciseSeed.byId(id)?.canDoWith(c.profile.gear) ?? false)
              .firstOrNull ??
          ids.first;
      return ExerciseSeed.byId(id);
    }
    return null;
  }

  static bool _wantsWorkout(String q) =>
      _has(q, r'home|hotel|travel\w*|no (equipment|gear|gym)|bodyweight|quiet|neighbou?rs?') ||
      (_minutesIn(q) != null) ||
      (_has(q, 'give|suggest|need|want|quick|short|find') &&
          _has(q, 'work ?outs?|session|hiit|cardio|circuit|stretch\\w*|mobility'));

  static int? _minutesIn(String q) {
    final m = RegExp(r'\b(\d{1,3}) ?(min|mins|minute|minutes)\b').firstMatch(q);
    if (m != null) return int.parse(m[1]!);
    if (_has(q, 'half an hour|half hour')) return 30;
    if (_has(q, 'an hour|one hour|1 hour')) return 60;
    return null;
  }

  static MealSlot _slotIn(String q, DateTime now) {
    if (_has(q, 'breakfast')) return MealSlot.breakfast;
    if (_has(q, 'lunch')) return MealSlot.lunch;
    if (_has(q, 'dinner|tonight|supper')) return MealSlot.dinner;
    if (_has(q, 'snacks?|hungry')) return MealSlot.snack;
    return MealSlotX.at(now);
  }

  // ----------------------------------------------------------------- answers

  static String _pain(String q, CoachContext c) {
    final where = _muscleIn(q);
    final joint = RegExp(
      r'\b(knee|elbow|wrist|hip|ankle|neck|lower back|shoulder)s?\b',
    ).firstMatch(q);
    final name = joint?[1] ?? where?.label.toLowerCase();
    return 'Do not train through pain${name == null ? '' : ' in your $name'}. Muscle ache the day '
        'after is normal. Sharp, one-sided or joint pain is not, and a physio or doctor should '
        'look at it if it lasts more than a few days.\n\n'
        'Until then:\n'
        '- Drop any move that brings it on\n'
        '- Train what does not hurt, lighter and slower\n'
        '- Stop the set the moment it returns'
        '\n[[workout:recovery]]';
  }

  static String _plateau(Exercise? named, CoachContext c) {
    final trend = named == null
        ? c.trends.where((t) => t.stalled).firstOrNull ?? c.trends.firstOrNull
        : c.trend(named.id);

    if (trend == null || trend.points.length < 3) {
      final lift = named?.name.toLowerCase();
      return '${lift == null ? 'I do not have enough logged sets to see a plateau.' : 'You have logged $lift ${_times(trend?.points.length ?? 0)} in the last ten weeks, so I cannot see a trend yet.'} '
          'Log three or four sessions with the real weights and ask me again.\n\n'
          'What usually works in the meantime: keep the weight, **add one rep a session**, and '
          'only go up when every set hits the top of your range.'
          '${named == null ? '' : '\n[[exercise:${named.id}]]'}';
    }

    final name = trend.exercise.name;
    final last = trend.last;
    if (!trend.stalled) {
      return 'Your $name is not stuck. Your estimated max is '
          '**${Fmt.dec1(trend.best.oneRepMax)} kg**, ${Fmt.signed(trend.change)} kg over '
          '${trend.points.length} sessions.\n\n'
          'Keep going: ${Fmt.dec1(last.weightKg)} kg for ${last.reps + 1} next time, and add '
          '2.5 kg once that feels solid.'
          '\n[[exercise:${trend.exercise.id}]]\n[[open:progress]]';
    }

    final back = (last.weightKg * 0.9 / 2.5).round() * 2.5;
    final checks = <String>[
      if (c.averageProtein case final p? when p < c.profile.proteinTargetG * 0.85)
        'Protein averages $p g against a target of ${c.profile.proteinTargetG} g. Fix this first',
      if (c.health?.sleepMinutes case final s? when s < 390)
        'You slept ${c.health!.sleepLabel}. Strength needs seven hours or more',
      if ((c.setsByMuscle()[trend.exercise.group] ?? 99) < 8)
        'Only ${c.setsByMuscle()[trend.exercise.group]} ${trend.exercise.group.label.toLowerCase()} '
            'sets in the last week. Aim for at least 10',
    ];
    return 'Yes, your $name has stalled. Your best was **${_kg(trend.best.weightKg)} for '
        '${trend.best.reps}** on ${Dates.friendly(trend.best.at)}, and the last '
        '${trend.sinceBest} sessions did not beat it.\n\n'
        'Reset it:\n'
        '1. Drop to ${_kg(back)} for sets of ${last.reps + 2}\n'
        '2. Add 2.5 kg a session while every rep is clean\n'
        '3. You should pass ${_kg(trend.best.weightKg)} in about '
        '${((trend.best.weightKg - back) / 2.5).ceil() + 1} sessions'
        '${checks.isEmpty ? '' : '\n\nAlso worth fixing:\n${checks.map((x) => '- $x').join('\n')}'}'
        '\n[[open:progress]]${_ask('What should I eat tonight?')}';
  }

  static String _kg(double v) => '${v == v.roundToDouble() ? v.round() : Fmt.dec1(v)} kg';

  static String _times(int n) => switch (n) {
    0 => 'no weighted sets',
    1 => 'once',
    2 => 'twice',
    _ => '$n times',
  };

  static String _swap(Exercise e, CoachContext c) {
    final out = <Exercise>[];
    final skip = <String>{e.id};
    while (out.length < 3) {
      final s = RoutineAdapter.substitute(e, c.profile.gear, exclude: skip);
      if (s == null) break;
      skip.add(s.id);
      out.add(s);
    }
    if (out.isEmpty) {
      return 'I do not have a good stand-in for ${e.name} with your equipment '
          '(${c.profile.gear.summary.toLowerCase()}).';
    }
    return 'Swap ${e.name} for one of these. You have what you need for all of them:\n'
        '${out.map((s) => '- **${s.name}** (${_targets(s)})').join('\n')}\n\n'
        'Start with the first one. It trains the same movement.'
        '${out.take(2).map((s) => '\n[[exercise:${s.id}]]').join()}';
  }

  static String _targets(Exercise e) =>
      ExerciseGuideSeed.byId(
        e.id,
      )?.primary.take(2).map((m) => m.label.toLowerCase()).join(' and ') ??
      e.group.label.toLowerCase();

  static String _form(Exercise e) {
    final g = ExerciseGuideSeed.byId(e.id);
    if (g == null) return '${e.name} trains your ${e.group.label.toLowerCase()}.';
    return '**${e.name}** trains your ${_targets(e)}.\n\n'
        '${g.steps.take(4).indexed.map((s) => '${s.$1 + 1}. ${s.$2}').join('\n')}'
        '${g.mistakes.isEmpty ? '' : '\n\nMost common mistake: ${_lowerFirst(g.mistakes.first)}'}'
        '\n[[exercise:${e.id}]]';
  }

  static String _lowerFirst(String s) => s.isEmpty ? s : '${s[0].toLowerCase()}${s.substring(1)}';

  static String _lift(Exercise e, CoachContext c) {
    final t = c.trend(e.id);
    if (t == null) {
      return 'You have not logged a weighted ${e.name} in the last ten weeks. Log one and I will '
          'track your best set and estimated max.\n[[exercise:${e.id}]]';
    }
    return 'Your best recent ${e.name} is **${_kg(t.best.weightKg)} for ${t.best.reps}**, an '
        'estimated max of ${Fmt.dec1(t.best.oneRepMax)} kg.\n\n'
        '${t.points.length < 2
            ? 'One session so far, so no trend yet.'
            : t.stalled
            ? 'The last ${t.sinceBest} sessions did not beat it.'
            : '${Fmt.signed(t.change)} kg on your estimated max over ${t.points.length} sessions.'}'
        '\n[[open:progress]]'
        '${t.stalled ? _ask('How do I break my ${_short(e)} plateau?') : ''}';
  }

  static String _short(Exercise e) => e.name.toLowerCase().replaceFirst('barbell ', '');

  static String _protein(String q, CoachContext c) {
    final p = c.profile;
    final perKg = Fmt.dec1(p.goal.proteinPerKg);
    final avg = c.averageProtein;
    if (_has(q, 'target|right|enough|need|should|how much')) {
      final verdict = avg == null
          ? 'You are on ${c.proteinEaten} g so far today.'
          : avg >= p.proteinTargetG * 0.9
          ? 'You average $avg g on the days you log, so you are there.'
          : 'You average $avg g on the days you log. That gap is worth more than any supplement.';
      return 'Yes, **${p.proteinTargetG} g a day** is right for you. That is $perKg g per kg at '
          '${Fmt.dec1(p.weightKg)} kg, which suits "${p.goal.label.toLowerCase()}".\n\n$verdict'
          '\n[[open:food]]${_ask('What should I eat to hit my protein?')}';
    }
    if (c.proteinLeft == 0) {
      return 'Done for today: ${c.proteinEaten} g against a target of ${p.proteinTargetG} g. '
          'More will not hurt, but it will not help much either.';
    }
    final foods = _foods(c).where((f) => f.proteinG * f.servingG / 100 >= 6).toList()
      ..sort((a, b) => (b.proteinG / b.kcal).compareTo(a.proteinG / a.kcal));
    return '**${c.proteinLeft} g to go** today (${c.proteinEaten} of ${p.proteinTargetG} g).\n\n'
        'Quickest ways to close it:\n'
        '${foods.take(4).map((f) => '- ${f.name}, ${f.servingLabel}: ${(f.proteinG * f.servingG / 100).round()} g').join('\n')}'
        '\n[[open:food]]';
  }

  /// Leaves meat and eggs out once a week of logs shows none.
  static List<FoodItem> _foods(CoachContext c) {
    final logged = [
      for (final d in c.week)
        for (final e in d.entries) ?FoodSeed.byId(e.foodId),
    ];
    final veg = logged.length >= 6 && logged.every((f) => f.isVeg);
    return veg ? FoodSeed.all.where((f) => f.isVeg).toList() : FoodSeed.all;
  }

  /// Plates worth eating, as food ids and how many servings.
  static const _plates = <(Set<MealSlot>, Map<String, double>)>[
    ({MealSlot.breakfast}, {'egg_whole': 3, 'bread_brown': 2}),
    ({MealSlot.breakfast}, {'oats': 1, 'milk': 1, 'whey': 1}),
    ({MealSlot.breakfast}, {'idli': 3, 'sambar': 1, 'curd': 1}),
    ({MealSlot.breakfast}, {'poha': 1, 'curd': 1}),
    ({MealSlot.breakfast}, {'dosa': 2, 'sambar': 1}),
    ({MealSlot.breakfast}, {'oats': 1, 'milk': 1, 'banana': 1}),
    ({MealSlot.lunch, MealSlot.dinner}, {'dal': 1, 'roti': 2, 'curd': 1}),
    ({MealSlot.lunch, MealSlot.dinner}, {'rajma': 1, 'rice_cooked': 1, 'salad': 1}),
    ({MealSlot.lunch, MealSlot.dinner}, {'chicken_breast': 1, 'rice_cooked': 1, 'salad': 1}),
    ({MealSlot.lunch, MealSlot.dinner}, {'chicken_breast': 1, 'roti': 2, 'salad': 1}),
    ({MealSlot.lunch, MealSlot.dinner}, {'fish_rohu': 1, 'rice_cooked': 1, 'broccoli': 1}),
    ({MealSlot.lunch, MealSlot.dinner}, {'paneer': 1, 'roti': 2, 'spinach': 1}),
    ({MealSlot.lunch, MealSlot.dinner}, {'soya_chunks': 1, 'rice_cooked': 1, 'salad': 1}),
    ({MealSlot.lunch, MealSlot.dinner}, {'tofu': 1, 'brown_rice': 1, 'broccoli': 1}),
    ({MealSlot.lunch, MealSlot.dinner}, {'chole': 1, 'roti': 2, 'salad': 1}),
    ({MealSlot.dinner}, {'egg_whole': 3, 'roti': 1, 'salad': 1}),
    ({MealSlot.dinner}, {'tofu': 1, 'salad': 1}),
    ({MealSlot.snack}, {'whey': 1, 'banana': 1}),
    ({MealSlot.snack}, {'curd': 1, 'papaya': 1}),
    ({MealSlot.snack}, {'almonds': 1, 'apple': 1}),
    ({MealSlot.snack}, {'egg_white': 4}),
    ({MealSlot.snack}, {'peanut_butter': 1, 'bread_brown': 2}),
    ({MealSlot.snack}, {'whey': 1, 'milk': 1}),
  ];

  static String meal(MealSlot slot, CoachContext c) {
    final left = c.kcalLeft;
    final empty = c.today?.entries.isEmpty ?? true;
    if (left < 120) {
      return c.proteinLeft > 15
          ? 'You are at your calories for today with ${c.proteinLeft} g of protein missing. If you '
                'are hungry, go lean: egg whites, whey in water, or curd. Tomorrow, start the day '
                'with protein.\n[[open:food]]'
          : 'You have had what you need today: ${Fmt.int0(c.kcalEaten)} kcal and '
                '${c.proteinEaten} g of protein. If you are truly hungry, have salad or fruit. '
                'One day over changes nothing.';
    }

    // Split what is left between this meal and the ones still to come.
    final rest = MealSlot.values.where(
      (s) => s.index >= slot.index && (c.today?.forSlot(s).isEmpty ?? true) || s == slot,
    );
    // With nothing logged there is no telling what was eaten, so plan a normal
    // meal. And no single meal should try to make up for a whole day.
    final share = empty
        ? slot.share
        : (slot.share / rest.fold(0.0, (v, s) => v + s.share) * left / c.profile.calorieTarget)
              .clamp(0.0, 0.45);
    final budget = c.profile.calorieTarget * share;
    final wantProtein = c.profile.proteinTargetG * share;
    final allowed = {for (final f in _foods(c)) f.id: f};

    final options = <({String text, double kcal, double protein, double cost})>[];
    for (final (slots, plate) in _plates) {
      if (!slots.contains(slot) || !plate.keys.every(allowed.containsKey)) continue;
      var kcal = 0.0, protein = 0.0;
      final parts = <String>[];
      for (final MapEntry(key: id, value: n) in plate.entries) {
        final f = allowed[id]!;
        kcal += f.kcal * f.servingG * n / 100;
        protein += f.proteinG * f.servingG * n / 100;
        parts.add(_portion(f, n));
      }
      final over = kcal - budget;
      options.add((
        text: parts.join(', '),
        kcal: kcal,
        protein: protein,
        cost:
            (over > 0 ? over * 1.5 : -over) / budget +
            (protein < wantProtein ? (wantProtein - protein) / (wantProtein + 1) : 0),
      ));
    }
    options.sort((a, b) => a.cost.compareTo(b.cost));

    final name = slot == MealSlot.snack ? 'a snack' : slot.label.toLowerCase();
    final aim = 'about ${(budget / 50).round() * 50} kcal and ${wantProtein.round()} g of protein';
    return '${empty ? 'You have not logged any food today, so I am planning for a normal day.' : 'You have **${Fmt.int0(left)} kcal and ${c.proteinLeft} g of protein** left today.'} '
        'For $name, aim for $aim:\n'
        '${options.take(3).map((o) => '- ${o.text}: ${o.kcal.round()} kcal, ${o.protein.round()} g protein').join('\n')}'
        '\n[[open:food]]';
  }

  static String _portion(FoodItem f, double n) {
    final name = f.name.replaceFirst(RegExp(r' \(.*\)$'), '');
    final unit = RegExp(r'^1 (\w+)').firstMatch(f.servingLabel)?[1];
    final count = n.round();
    // "3 idli", "2 slices of brown bread", "1 bowl of dal", "150 g tofu"
    if (unit == null) return '${(f.servingG * n).round()} g ${name.toLowerCase()}';
    if (name.toLowerCase().contains(unit) || unit == 'white' || unit == 'medium') {
      final word = unit == 'white'
          ? 'egg white'
          : unit == 'medium'
          ? name.toLowerCase()
          : unit;
      return '$count $word${count == 1 || word == 'idli' ? '' : 's'}';
    }
    return '$count $unit${count == 1 ? '' : 's'} of ${name.toLowerCase()}';
  }

  static String _water(CoachContext c) {
    final target = c.profile.waterTargetMl, had = c.today?.waterMl ?? 0;
    final glasses = ((target - had) / 250).ceil();
    return glasses <= 0
        ? 'You have had ${Fmt.water(had)} today. That is your target, well done.'
        : 'Aim for **${Fmt.water(target)}** a day at your weight. You have logged ${Fmt.water(had)}, '
              'so about $glasses more glasses. Add one for every half hour of hard training.'
              '\n[[open:food]]';
  }

  static String _findWorkout(String q, MuscleGroup? muscle, CoachContext c) {
    final atHome = _has(q, r'home|hotel|travel\w*|quiet|neighbou?rs?');
    final nothing = _has(q, 'no (equipment|gear|gym)|bodyweight|nothing|without');
    final owned = <Gear>{
      if (!nothing && !c.profile.gear.hasGym) ...c.profile.gear,
      // A gym member's living room is assumed empty unless they say otherwise.
      if (_has(q, 'dumb ?bells?')) Gear.dumbbells,
      if (_has(q, 'bands?')) Gear.band,
      if (_has(q, 'kettle ?bells?')) Gear.kettlebell,
      if (_has(q, 'rope|skipping')) Gear.jumpRope,
    };
    final quiet = _has(q, r'quiet|neighbou?rs?|no jump(s|ing)?|apartment|flat|silent');
    final minutes = _minutesIn(q) ?? (_has(q, 'quick|short') ? 10 : null);
    final focus = _has(q, 'cardio|hiit|sweat|tabata|fat burn\\w*')
        ? WorkoutFocus.cardio
        : _has(q, 'stretch\\w*|mobility|loosen|warm ?up|stiff')
        ? WorkoutFocus.mobility
        : switch (muscle) {
            MuscleGroup.legs => WorkoutFocus.lower,
            MuscleGroup.core => WorkoutFocus.core,
            null => null,
            _ => WorkoutFocus.upper,
          };
    final level = _has(q, 'easy|beginner|gentle|light')
        ? Difficulty.beginner
        : _has(q, 'hard|tough|brutal|advanced|intense')
        ? Difficulty.advanced
        : c.stats.totalWorkouts < 8
        ? Difficulty.beginner
        : Difficulty.intermediate;

    if (_has(q, 'plan|program|programme|weeks?')) {
      final plans =
          HomeWorkoutSeed.plans.where((p) => p.canDoWith(owned) && (!quiet || p.quiet)).toList()
            ..sort(
              (a, b) => (a.level.index - level.index).abs().compareTo(
                (b.level.index - level.index).abs(),
              ),
            );
      if (plans.isNotEmpty) {
        return 'These plans need ${owned.isEmpty ? 'no equipment' : 'only what you have'}:\n'
            '${plans.take(3).map((p) => '- **${p.name}**: ${p.weeks} weeks, ${p.perWeek} a week. ${p.blurb}').join('\n')}'
            '${plans.take(2).map((p) => '\n[[plan:${p.id}]]').join()}';
      }
    }

    final found = HomeWorkoutSeed.find(
      owned: owned,
      minutes: minutes,
      quiet: quiet,
      focus: focus,
      level: level,
    );
    if (found.isEmpty) {
      return 'I do not have one that fits all of that. Have a look through the list and filter by '
          'time and equipment.\n[[open:workouts]]';
    }
    final pick = found.first;
    final gym = c.profile.gear.hasGym && !atHome && !nothing;
    return 'Do **${pick.name}**: ${pick.minutes} minutes, ${pick.level.label.toLowerCase()}, '
        '${pick.gear.isEmpty ? 'no equipment' : pick.gear.summary.toLowerCase()}'
        '${pick.quiet ? ', no jumping' : ''}.\n\n${pick.blurb}'
        '${found.length > 1 ? '\n\nOr try ${found.skip(1).take(2).map((w) => '${w.name} (${w.minutes} min)').join(' or ')}.' : ''}'
        '${gym ? '\n\nAll of these work at the gym too.' : ''}'
        '\n[[open:build]]'
        '${found.take(3).map((w) => '\n[[workout:${w.id}]]').join()}';
  }

  static String _heart(CoachContext c) {
    final max = HeartMath.maxFor(c.profile.age);
    String range(HeartZone z) {
      final (lo, hi) = HeartMath.range(z, max);
      return '$lo to $hi';
    }

    final last = c.sessions.where((s) => s.heart != null).firstOrNull;
    return 'At ${c.profile.age}, your maximum is around **$max bpm**. That gives:\n'
        '- Easy, ${range(HeartZone.easy)}: you can talk in full sentences\n'
        '- Steady, ${range(HeartZone.steady)}: a few words at a time\n'
        '- Hard, ${range(HeartZone.hard)}: one word answers\n'
        '- Max, ${range(HeartZone.max)}: under a minute or two\n\n'
        '${last == null ? 'Connect a chest strap or a watch to see this live while you train.' : 'In ${last.title} you averaged ${last.heart!.avg} and peaked at ${last.heart!.max}.'}'
        '\n[[open:devices]]';
  }

  static String _outings(CoachContext c) {
    final all = [
      for (final s in c.sessions)
        if (s.activity != null) s,
    ];
    if (all.isEmpty) {
      return 'You have not tracked a run, ride or walk yet, so start easy: **20 minutes, at a pace '
          'where you can still talk**. Walk whenever you need to. Two of those a week for a month '
          'beats one heroic 10 km.\n\n'
          'FORGE keeps the map, your pace and each kilometre.\n[[open:run]]';
    }
    final last = all.first;
    final a = last.activity!;
    double kmSince(int from, int to) => all.fold(0.0, (v, s) {
      final ago = c.now.startOfDay.difference(s.startedAt.startOfDay).inDays;
      return ago >= from && ago < to ? v + s.activity!.distanceM / 1000 : v;
    });
    final now = kmSince(0, 7), before = kmSince(7, 14);
    final String advice;
    if (before >= 5 && now > before * 1.3) {
      advice =
          'You did ${Fmt.dec1(now)} km in the last seven days, up from ${Fmt.dec1(before)}. '
          '**Hold it there for a week.** Shins and knees adapt slower than lungs.';
    } else if (a.splits.where((s) => s.full).length >= 4 &&
        a.splits[a.splits.where((s) => s.full).length - 1].seconds >
            a.splits.first.seconds * 1.08) {
      advice =
          'You started faster than you finished. **Go out 10 seconds a kilometre slower** next time '
          'and you will end up quicker overall.';
    } else {
      advice =
          'Next time, **add about ten percent**: '
          '${a.distanceM >= 1000 ? '${Fmt.dec1(a.distanceM / 1000 * 1.1)} km at the same effort' : 'a few more minutes at the same effort'}. '
          'Keep most outings easy enough to talk, and make one a week hard.';
    }
    return 'Your last one: ${last.title}, ${CoachContext.describe(a)}.\n\n$advice'
        '\n[[open:run]]';
  }

  static String _recovery(CoachContext c) {
    final recent = c.sessionsWithin(3).length;
    final h = c.health;
    final low = (h?.sleepMinutes ?? 999) < 360;
    final facts = <String>[
      if (h?.sleepLabel case final s?) 'You slept $s',
      'You have ${recent == 0
          ? 'not trained'
          : recent == 1
          ? 'trained once'
          : 'trained $recent times'} in the last three days',
      if (c.averageProtein case final p? when p < c.profile.proteinTargetG * 0.85)
        'Protein averages $p g, under your ${c.profile.proteinTargetG} g target',
    ];
    final advice = low || recent >= 3
        ? '**Take it easy today.** Do something light, or rest. You will lose nothing.'
        : 'You are fine to train. Warm up well, and if the first work set feels heavy, '
              '**cut one set from everything** and stop two reps early.';
    return '$advice\n\n${facts.map((f) => '- $f').join('\n')}\n\n'
        'Soreness fades in two or three days. Walking, food and sleep speed it up more than '
        'anything you can buy.'
        '\n[[workout:recovery]]';
  }

  static String _muscle(MuscleGroup g, CoachContext c) {
    final sets = c.setsByMuscle()[g] ?? 0;
    final before = (c.setsByMuscle(days: 28)[g] ?? 0) / 4;
    // "leg sets", not "legs sets".
    final name = g.label.toLowerCase().replaceFirst(RegExp(r's$'), '');
    final verdict = sets >= 10
        ? '**Yes.** $sets $name sets in the last seven days is enough to grow. More than 20 adds '
              'fatigue faster than muscle.'
        : sets >= 6
        ? '**Nearly.** $sets $name sets in the last seven days keeps what you have. Get to 10 to grow.'
        : sets == 0
        ? '**No.** You have not logged any $name sets in the last seven days.'
        : '**Not yet.** Only $sets $name ${sets == 1 ? 'set' : 'sets'} in the last seven days. '
              'Aim for at least 10.';
    final gear = c.profile.gear;
    final ideas = _ideas(g, gear);
    return '$verdict'
        '${before >= 1 ? ' Your four-week average is ${before.round()} a week.' : ''}\n\n'
        '${sets >= 10 ? 'Keep it there. Add weight or reps before you add sets.' : 'Add ${sets >= 6 ? 'one' : 'two'} of these, three sets each:\n${ideas.map((e) => '- ${e.name}').join('\n')}'}'
        '${sets >= 10 ? '' : ideas.take(2).map((e) => '\n[[exercise:${e.id}]]').join()}'
        '\n[[open:week]]${_ask('Which muscles am I neglecting?')}';
  }

  /// Big moves first, from what they can actually do.
  static List<Exercise> _ideas(MuscleGroup g, Set<Gear> gear) {
    final fits = ExerciseSeed.all.where((e) => e.group == g && e.canDoWith(gear)).toList();
    int rank(Exercise e) {
      final guide = ExerciseGuideSeed.byId(e.id);
      final compound = guide?.mechanic == Mechanic.compound ? 0 : 2;
      final loaded = e.gear == null && gear.isNotEmpty ? 1 : 0;
      return compound + loaded;
    }

    final order = {for (final (i, e) in fits.indexed) e.id: i};
    fits.sort((a, b) {
      final r = rank(a).compareTo(rank(b));
      return r != 0 ? r : order[a.id]!.compareTo(order[b.id]!);
    });
    return fits.take(3).toList();
  }

  static String _balance(CoachContext c) {
    final sets = c.setsByMuscle(days: 14).entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    if (sets.every((e) => e.value == 0)) {
      return 'You have not logged any sets in the last two weeks, so everything is due. A full-body '
          'session is the best way back in.\n[[workout:full_20]]${_ask('What should I do today?')}';
    }
    final low = sets.first;
    final high = sets.last;
    final ideas = _ideas(low.key, c.profile.gear);
    return 'Your ${low.key.label.toLowerCase()} ${low.key == MuscleGroup.legs || low.key == MuscleGroup.arms || low.key == MuscleGroup.shoulders ? 'get' : 'gets'} '
        'the least: **${low.value} sets in two weeks**, against ${high.value} for '
        '${high.key.label.toLowerCase()}.\n\n'
        'All of them, two weeks:\n'
        '${sets.reversed.map((e) => '- ${e.key.label}: ${e.value}').join('\n')}'
        '${ideas.isEmpty ? '' : '\n\nEasiest fix: three sets of ${ideas.first.name} at the start of your next session.\n[[exercise:${ideas.first.id}]]'}'
        '\n[[open:week]]';
  }

  static String _today(CoachContext c) {
    final tired = (c.health?.sleepMinutes ?? 999) < 360
        ? '\n\nYou slept ${c.health!.sleepLabel}, so stop two reps short of failure today.'
        : '';
    if (c.trainedToday) {
      final next = c.nextPlanned;
      return 'You have already trained today: ${c.lastSession!.title}, '
          '${c.lastSession!.activity == null ? '${c.lastSession!.totalSets} sets' : CoachContext.describe(c.lastSession!.activity!)}. '
          '**Now eat and sleep.** '
          '${c.proteinLeft > 0 ? 'You still need ${c.proteinLeft} g of protein.' : 'Protein is done too.'}'
          '${next == null ? '' : '\n\nNext up: ${next.$1.name} ${_when(next.$2, c.now)}.'}'
          '\n[[open:food]]${_ask('What should I eat tonight?')}';
    }
    if (c.plannedToday.firstOrNull case final r? when r.exercises.isNotEmpty) {
      final first = ExerciseSeed.byId(r.exercises.first.exerciseId);
      final trend = first == null ? null : c.trend(first.id);
      return 'Today is **${r.name}**: ${r.exercises.length} exercises, about '
          '${r.estimatedMinutes} minutes.'
          '${trend == null ? '' : '\n\nStart with ${first!.name}. Last time you did ${_kg(trend.last.weightKg)} for ${trend.last.reps}, so go for ${trend.last.reps + 1}.'}'
          '$tired\n[[start:${r.id}]]${_ask('Can I do something shorter at home?')}';
    }
    if (c.plan case final p? when p.done < p.plan.total) {
      final w = p.plan.workoutAt(p.next);
      return 'Next in ${p.plan.name}: **${w.name}**, ${w.minutes} minutes. You have done '
          '${p.done} of ${p.plan.total}.$tired\n[[plan:${p.plan.id}]]';
    }
    final gap = c.daysSinceLast;
    if (gap != null && gap <= 1 && c.sessionsWithin(7).length >= c.profile.weeklyWorkoutTarget) {
      return 'Nothing is scheduled, and you have hit your ${c.profile.weeklyWorkoutTarget} '
          'workouts this week. **Rest.** A walk and a proper dinner will do more for you than '
          'another session.\n[[workout:recovery]]';
    }
    // A routine with no day on it is still the best plan they have. Take the
    // one left longest.
    final own = [
      for (final r in c.routines)
        if (r.exercises.isNotEmpty) r,
    ];
    if (own.isNotEmpty) {
      int since(Routine r) {
        final i = c.sessions.indexWhere((s) => s.routineId == r.id);
        return i < 0 ? 1 << 20 : i;
      }

      own.sort((a, b) => since(b).compareTo(since(a)));
      final r = own.first;
      return 'Nothing is scheduled today, so do the one you have left longest: **${r.name}**, '
          'about ${r.estimatedMinutes} minutes.$tired'
          '\n[[start:${r.id}]]${_ask('Can I do something shorter at home?')}';
    }

    final sets = c.setsByMuscle();
    final low = sets.entries.reduce((a, b) => b.value < a.value ? b : a).key;
    final owned = c.profile.gear.hasGym ? const <Gear>{} : c.profile.gear;
    final w = HomeWorkoutSeed.find(
      owned: owned,
      minutes: 20,
      focus: gap == null
          ? null
          : switch (low) {
              MuscleGroup.legs => WorkoutFocus.lower,
              MuscleGroup.core => WorkoutFocus.core,
              _ => WorkoutFocus.upper,
            },
      level: c.stats.totalWorkouts < 8 ? Difficulty.beginner : Difficulty.intermediate,
    ).first;
    return '${gap == null
            ? 'No workouts logged yet, so start small.'
            : gap >= 3
            ? 'It has been $gap days since your last workout.'
            : 'Nothing is scheduled today.'} '
        'Do **${w.name}**, ${w.minutes} minutes, ${w.gear.isEmpty ? 'no equipment' : w.gear.summary.toLowerCase()}. '
        '${sets[low] == 0 && gap != null ? '${low.label} ${low == MuscleGroup.legs || low == MuscleGroup.arms || low == MuscleGroup.shoulders ? 'have' : 'has'} had nothing this week.' : 'It covers what you need.'}'
        '$tired\n[[workout:${w.id}]]\n[[open:workouts]]';
  }

  static String _motivate(CoachContext c) {
    final w = HomeWorkoutSeed.find(owned: const {}, minutes: 10).first;
    final n = c.stats.totalWorkouts;
    return 'You do not need to feel like it. **Do ten minutes.** If you still want to stop then, '
        'stop, and it still counts.\n\n'
        '${n == 0
            ? 'The first one is the hardest.'
            : n == 1
            ? 'You have done this once already.'
            : 'You have done this $n times already.'}'
        '${c.plannedToday.isEmpty ? '' : '\n[[start:${c.plannedToday.first.id}]]'}'
        '\n[[workout:${w.id}]]';
  }

  static String _when(int days, DateTime now) =>
      days == 1 ? 'tomorrow' : 'on ${_days[now.add(Duration(days: days)).weekday - 1]}';

  static const _days = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  static String _weight(String q, CoachContext c) {
    final p = c.profile;
    final gain =
        _has(q, 'bulk\\w*|gain(ing)?') ||
        (!_has(q, 'lose|losing|fat|cut(ting)?|belly') && p.goal == FitnessGoal.buildMuscle);
    final rate = c.weightPerWeek;
    final pct = rate == null ? null : rate / p.weightKg * 100;
    final trend = rate == null
        ? 'I need a few weigh-ins over two weeks to see your trend. Same time, same scale, '
              'two or three mornings a week.'
        : 'You are changing by **${Fmt.signed(rate)} kg a week**. '
              '${gain
                  ? pct! > 0.5
                        ? 'That is fast for muscle. Trim 200 kcal a day.'
                        : pct < 0.1
                        ? 'That is too slow to build on. Add 200 kcal a day.'
                        : 'That is the right pace.'
                  : pct! < -1
                  ? 'That is too fast, and some of it will be muscle. Add 200 kcal a day.'
                  : pct > -0.2
                  ? 'To lose fat, aim for ${Fmt.dec1(p.weightKg * 0.005)} to ${Fmt.dec1(p.weightKg * 0.0075)} kg a week. Take 200 kcal off, or walk 30 minutes more.'
                  : 'That is a good, steady pace. Change nothing.'}';
    final head = gain
        ? 'Gain slowly and lift heavy.'
        : 'You cannot pick where fat comes off, but a small, steady deficit takes it off everywhere.';
    // The saved target follows the saved goal, which may not be this question.
    final fits = gain ? p.calorieTarget > p.tdee : p.calorieTarget < p.tdee;
    final kcal = fits
        ? p.calorieTarget
        : gain
        ? p.tdee + 250
        : math.max(1200, p.tdee - 400);
    final change = fits
        ? ''
        : '\n\nYour goal in FORGE is "${p.goal.label.toLowerCase()}". Change it in your profile and '
              'every target will follow.';
    return '$head\n\n$trend\n\n'
        '- Eat about ${Fmt.int0((kcal / 10).round() * 10)} kcal a day\n'
        '- Hit ${p.proteinTargetG} g of protein\n'
        '- Lift ${p.weeklyWorkoutTarget} times a week so the change is ${gain ? 'muscle' : 'fat, not muscle'}$change'
        '\n[[open:weigh-in]]${gain ? '' : '\n[[plan:lean]]'}';
  }

  static String _week(CoachContext c) {
    final week = c.sessionsWithin(7);
    final target = c.profile.weeklyWorkoutTarget;
    if (week.isEmpty) {
      return 'No workouts in the last seven days'
          '${c.daysSinceLast == null ? '' : ', and ${c.daysSinceLast} days since the last one'}. '
          'That is fixable today with twenty minutes.'
          '${_ask('What should I do today?')}${_ask('Give me a 10 minute workout')}';
    }
    final volume = week.fold(0.0, (v, s) => v + s.totalVolume);
    final km = week.fold(0.0, (v, s) => v + (s.activity?.distanceM ?? 0)) / 1000;
    final sets = c.setsByMuscle().entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final up = c.trends.where((t) => t.change > 0 && !t.stalled).take(2);
    final stuck = c.trends.where((t) => t.stalled).firstOrNull;
    final lines = <String>[
      [
        '${week.length} of $target workouts',
        if (volume > 0 || km < 0.1) '${Fmt.int0(volume)} kg lifted',
        if (km >= 0.1) '${Fmt.dec1(km)} km covered',
      ].join(', '),
      if (sets.first.value == 0)
        'No strength sets yet'
      else
        'Most work: ${sets.first.key.label.toLowerCase()} (${sets.first.value} sets). '
            'Least: ${sets.last.key.label.toLowerCase()} (${sets.last.value})',
      for (final t in up) '${t.exercise.name} is up ${Fmt.dec1(t.change)} kg',
      if (c.averageProtein case final p?) 'Protein averages $p of ${c.profile.proteinTargetG} g',
      if (c.weightPerWeek case final w?) 'Weight is moving ${Fmt.signed(w)} kg a week',
    ];
    final fix = stuck != null
        ? 'Next thing to fix: your ${stuck.exercise.name} has stalled.'
        : (c.averageProtein ?? 999) < c.profile.proteinTargetG * 0.85
        ? 'Next thing to fix: protein.'
        : sets.last.value < 6
        ? 'Next thing to fix: more ${sets.last.key.label.toLowerCase()}.'
        : 'Nothing to fix. Do the same again, slightly heavier.';
    return '${week.length >= target ? '**Good week.**' : '**On the way.** ${target - week.length} to go for your weekly target.'}\n\n'
        '${lines.map((l) => '- $l').join('\n')}\n\n$fix'
        '\n[[open:progress]]'
        '${stuck != null ? _ask('How do I break my ${_short(stuck.exercise)} plateau?') : _ask('Which muscles am I neglecting?')}';
  }

  /// Looks at what the routines ask for in a week, not what was logged.
  static String splitReview(CoachContext c) {
    final active = c.routines.where((r) => r.weekdays.isNotEmpty && r.exercises.isNotEmpty);
    if (active.isEmpty) {
      return c.routines.isEmpty
          ? 'You have no routines yet. Build one, or follow a ready-made home plan.'
                '\n[[plan:start]]\n[[open:workouts]]'
          : 'None of your routines are scheduled, so there is no week to review. Pick days for them '
                'first.\n[[open:week]]';
    }
    final sets = {for (final g in CoachContext.trainable) g: 0};
    final days = <int>{};
    for (final r in active) {
      days.addAll(r.weekdays);
      for (final re in r.exercises) {
        final g = ExerciseSeed.byId(re.exerciseId)?.group;
        if (g != null && sets.containsKey(g)) sets[g] = sets[g]! + re.sets * r.weekdays.length;
      }
    }
    final order = sets.entries.toList()..sort((a, b) => a.value.compareTo(b.value));
    // Arms and core get worked by the big lifts, so they need less of their own.
    int need(MuscleGroup g) => g == MuscleGroup.arms || g == MuscleGroup.core ? 6 : 10;
    final weak = order.where((e) => e.value < need(e.key)).firstOrNull;
    final push = sets[MuscleGroup.chest]! + sets[MuscleGroup.shoulders]!;
    final pull = sets[MuscleGroup.back]!;

    final String verdict;
    final String fix;
    var tags = '';
    if (weak != null) {
      final ideas = _ideas(weak.key, c.profile.gear);
      final home = active.reduce((a, b) => a.totalSets <= b.totalSets ? a : b);
      verdict =
          'Biggest gap: **${weak.key.label.toLowerCase()}**, at ${weak.value} sets a week. '
          'Aim for ${need(weak.key)} or more.';
      fix = ideas.isEmpty
          ? ''
          : 'Add ${ideas.take(2).map((e) => '${need(weak.key) - weak.value > 6 ? 4 : 3} sets of ${e.name}').join(' and ')} '
                'to ${home.name}.';
      tags = ideas.take(1).map((e) => '\n[[exercise:${e.id}]]').join();
    } else if (push > pull * 1.8) {
      verdict =
          'You press far more than you pull: $push sets against $pull. Over time that rounds the '
          'shoulders.';
      fix = 'Swap one pressing exercise for a row.';
    } else if (days.length >= 6) {
      verdict =
          'The volume is good, but ${days.length} training days leaves little room to recover.';
      fix = 'Make one of them optional.';
    } else {
      verdict = 'This is a solid week. Every muscle gets enough work.';
      fix = 'Leave it alone for eight weeks and just add weight.';
    }
    return '$verdict\n\n$fix\n\nSets planned per week:\n'
        '${order.reversed.map((e) => '- ${e.key.label}: ${e.value}').join('\n')}$tags\n[[open:week]]';
  }

  static final _knowledge = <(String, String Function(CoachContext))>[
    (
      'warm ?ups?|warming up',
      (_) =>
          'Five minutes of easy movement, then the first lift: **half the weight for 8, three '
          'quarters for 4**, then start. No long stretches before lifting. Save those for after.'
          '\n[[workout:morning]]',
    ),
    (
      'creatine',
      (_) =>
          'Creatine is the one supplement worth the money for most people. **3 to 5 g a day**, any '
          'time, with water. No loading needed. Expect a kilo or so of water weight at first. If '
          'you have a kidney condition, ask your doctor before you start.',
    ),
    (
      'supplements?|pre ?workout|bcaas?|whey',
      (c) =>
          'Food first. After that: whey if you miss your ${c.profile.proteinTargetG} g of protein, '
          'creatine at 3 to 5 g a day, and coffee before training if you like it. Skip the rest.',
    ),
    (
      'how many (sets|reps)|rep range|sets and reps|reps',
      (c) => switch (c.profile.goal) {
        FitnessGoal.getStronger =>
          'For strength: **3 to 5 sets of 3 to 6** on the big lifts, resting two to three minutes. '
              'Then 8 to 12 on everything else.',
        FitnessGoal.loseFat =>
          'Keep lifting in the **6 to 12** range, three sets each. Heavy work tells your body to '
              'keep its muscle while the deficit takes the fat.',
        _ =>
          'For muscle: **10 to 20 sets per muscle a week**, mostly 6 to 15 reps, each set ending '
              'one to three reps before you would fail.',
      },
    ),
    (
      'rest between|how long .*rest|rest times?',
      (_) =>
          '**Two to three minutes** on heavy compound lifts, 60 to 90 seconds on smaller ones, and '
          '15 to 30 in circuits. If your reps drop fast from set to set, rest longer.',
    ),
    (
      'cardio|running|run',
      (c) =>
          'Cardio will not eat your muscle. Two or three sessions of 20 to 30 minutes is plenty. '
          'Do it after lifting or on another day, and keep most of it easy enough to talk.'
          '\n[[workout:cardio_easy]]${_ask('What are my heart rate zones?')}',
    ),
    (
      'alcohol|beer|drunk',
      (_) =>
          'One or two drinks now and then will not undo your training. A big night costs you a day '
          'or two of recovery, mostly through bad sleep. Drink water with it and eat properly '
          'first.',
    ),
    (
      'beginner|new to|start(ing)?( out)?|never trained',
      (c) =>
          'Three sessions a week, the same few moves, a little more each time. That is the whole '
          'secret for the first six months.'
          '${c.profile.gear.hasGym ? _ask('Review my split') : ''}\n[[plan:start]]',
    ),
  ];

  static String _lost(CoachContext c) =>
      'I did not follow that one. I work from your logs, so I am best at questions like these.'
      '${suggestions(c).take(4).map(_ask).join()}';

  /// Questions worth asking right now, most useful first.
  static List<String> suggestions(CoachContext c) {
    final stuck = c.trends.where((t) => t.stalled).firstOrNull;
    final neglected = c.sessionsWithin(14).isEmpty
        ? null
        : c.setsByMuscle(days: 14).entries.reduce((a, b) => b.value < a.value ? b : a);
    return [
      if (!c.trainedToday) 'What should I do today?',
      if (c.now.hour >= 17 && c.kcalLeft > 120) 'What should I eat tonight?',
      if (stuck != null) 'How do I break my ${_short(stuck.exercise)} plateau?',
      if (c.trainedToday) 'How is my week going?',
      if (neglected != null && neglected.value < 8)
        'Am I training my ${neglected.key.label.toLowerCase()} enough?',
      if (c.now.hour < 17 && c.kcalLeft > 120) 'What should I eat next?',
      'Give me a quiet 20 minute home workout',
      if (!c.trainedToday) 'How is my week going?',
      'Is my protein target right?',
      'How should I warm up?',
    ];
  }
}
