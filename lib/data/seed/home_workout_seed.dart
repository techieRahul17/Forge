import '../models/exercise.dart';
import '../models/exercise_guide.dart';
import '../models/home_workout.dart';

const _easy = Difficulty.beginner;
const _mid = Difficulty.intermediate;
const _hard = Difficulty.advanced;

/// Ready-made sessions for a living room. Every move is in the exercise
/// library, so each one has a demo, and gear and length are computed.
abstract final class HomeWorkoutSeed {
  static const all = <HomeWorkout>[
    // ---------------------------------------------------------- no equipment
    HomeWorkout(
      id: 'seven',
      name: 'Seven-minute classic',
      blurb: 'Twelve moves, thirty seconds each, barely any rest. Done before the kettle cools.',
      focus: WorkoutFocus.fullBody,
      level: _mid,
      rounds: 1,
      restSec: 10,
      moves: [
        Move.time('jumping_jacks', 30),
        Move.time('wall_sit', 30),
        Move.time('pushup', 30),
        Move.time('crunch', 30),
        Move.time('step_up', 30),
        Move.time('air_squat', 30),
        Move.time('chair_dip', 30),
        Move.time('plank', 30),
        Move.time('high_knees', 30),
        Move.time('reverse_lunge', 30),
        Move.time('wide_pushup', 30),
        Move.time('side_plank', 30),
      ],
    ),
    HomeWorkout(
      id: 'first_day',
      name: 'First day back',
      blurb: 'An easy way in if it has been a while. Stop each set while it still feels good.',
      focus: WorkoutFocus.fullBody,
      level: _easy,
      rounds: 2,
      restSec: 40,
      quiet: true,
      moves: [
        Move.reps('air_squat', 10),
        Move.reps('knee_pushup', 8),
        Move.reps('glute_bridge', 12),
        Move.reps('bird_dog', 8),
        Move.time('plank', 20),
      ],
    ),
    HomeWorkout(
      id: 'full_20',
      name: 'Full body 20',
      blurb: 'Push, legs, hips and core in twenty minutes. The one to repeat every week.',
      focus: WorkoutFocus.fullBody,
      level: _mid,
      rounds: 3,
      restSec: 25,
      quiet: true,
      moves: [
        Move.reps('air_squat', 15),
        Move.reps('pushup', 12),
        Move.reps('reverse_lunge', 12),
        Move.reps('superman', 12),
        Move.reps('glute_bridge', 15),
        Move.time('plank', 40),
      ],
    ),
    HomeWorkout(
      id: 'quiet_full',
      name: 'Quiet neighbours',
      blurb: 'A proper sweat with both feet on the floor. Good for flats and late nights.',
      focus: WorkoutFocus.fullBody,
      level: _easy,
      rounds: 3,
      restSec: 20,
      quiet: true,
      moves: [
        Move.time('inchworm', 40),
        Move.time('reverse_lunge', 40),
        Move.time('knee_pushup', 40),
        Move.time('good_morning_bw', 40),
        Move.time('dead_bug', 40),
        Move.time('wall_sit', 30),
      ],
    ),
    HomeWorkout(
      id: 'tabata',
      name: 'Tabata four by eight',
      blurb: 'Twenty seconds flat out, ten seconds off, for sixteen minutes. Short and not kind.',
      focus: WorkoutFocus.cardio,
      level: _hard,
      rounds: 8,
      restSec: 10,
      moves: [
        Move.time('jump_squat', 20),
        Move.time('mountain_climber', 20),
        Move.time('burpee', 20),
        Move.time('high_knees', 20),
      ],
    ),
    HomeWorkout(
      id: 'hiit_15',
      name: 'HIIT 15',
      blurb: 'Forty on, twenty off. Pick a pace you can still hold in the last round.',
      focus: WorkoutFocus.cardio,
      level: _mid,
      rounds: 3,
      restSec: 20,
      moves: [
        Move.time('jumping_jacks', 40),
        Move.time('air_squat', 40),
        Move.time('mountain_climber', 40),
        Move.time('butt_kicks', 40),
        Move.time('burpee', 40),
      ],
    ),
    HomeWorkout(
      id: 'cardio_easy',
      name: 'Easy cardio',
      blurb: 'Light on the joints and enough to get your heart going. You should be able to talk.',
      focus: WorkoutFocus.cardio,
      level: _easy,
      rounds: 3,
      restSec: 25,
      moves: [
        Move.time('butt_kicks', 35),
        Move.time('step_up', 35),
        Move.time('jumping_jacks', 35),
        Move.time('inchworm', 35),
      ],
    ),
    HomeWorkout(
      id: 'legs_glutes',
      name: 'Legs and glutes',
      blurb: 'One leg at a time, because your bodyweight is heavier that way.',
      focus: WorkoutFocus.lower,
      level: _mid,
      rounds: 3,
      restSec: 45,
      quiet: true,
      circuit: false,
      moves: [
        Move.reps('bulgarian_split_squat', 10),
        Move.reps('single_leg_bridge', 12),
        Move.reps('air_squat', 20),
        Move.reps('donkey_kick', 15),
        Move.reps('calf_raise_bw', 20),
        Move.time('wall_sit', 45),
      ],
    ),
    HomeWorkout(
      id: 'jump_legs',
      name: 'Springy legs',
      blurb: 'Power first, then strength. Land softly and reset between jumps.',
      focus: WorkoutFocus.lower,
      level: _hard,
      rounds: 4,
      restSec: 40,
      moves: [
        Move.reps('tuck_jump', 8),
        Move.reps('jump_squat', 12),
        Move.reps('reverse_lunge', 16),
        Move.reps('single_leg_bridge', 12),
        Move.reps('calf_raise_bw', 20),
      ],
    ),
    HomeWorkout(
      id: 'push_home',
      name: 'Push-up ladder',
      blurb: 'Pressing from hardest to easiest, so you never run out of reps.',
      focus: WorkoutFocus.upper,
      level: _mid,
      rounds: 3,
      restSec: 45,
      quiet: true,
      moves: [
        Move.reps('decline_pushup', 8),
        Move.reps('pike_pushup', 8),
        Move.reps('pushup', 10),
        Move.reps('chair_dip', 12),
        Move.reps('knee_pushup', 12),
      ],
    ),
    HomeWorkout(
      id: 'back_posture',
      name: 'Desk back',
      blurb: 'For rounded shoulders and a stiff upper back. Use a sturdy table for the rows.',
      focus: WorkoutFocus.upper,
      level: _easy,
      rounds: 3,
      restSec: 30,
      quiet: true,
      moves: [
        Move.reps('table_row', 10),
        Move.reps('reverse_snow_angel', 12),
        Move.reps('superman', 12),
        Move.reps('bird_dog', 10),
        Move.time('arm_circles', 30),
      ],
    ),
    HomeWorkout(
      id: 'upper_no_gear',
      name: 'Upper body, no gear',
      blurb: 'Chest, back, shoulders and arms with a chair, a table and the floor.',
      focus: WorkoutFocus.upper,
      level: _mid,
      rounds: 3,
      restSec: 45,
      quiet: true,
      circuit: false,
      moves: [
        Move.reps('pushup', 12),
        Move.reps('table_row', 10),
        Move.reps('pike_pushup', 8),
        Move.reps('chair_dip', 12),
        Move.reps('reverse_snow_angel', 12),
        Move.reps('diamond_pushup', 8),
      ],
    ),
    HomeWorkout(
      id: 'core_10',
      name: 'Core 10',
      blurb: 'Front, sides and lower back in ten minutes. Slow beats fast here.',
      focus: WorkoutFocus.core,
      level: _easy,
      rounds: 2,
      restSec: 15,
      quiet: true,
      moves: [
        Move.time('dead_bug', 35),
        Move.time('plank', 35),
        Move.time('bicycle_crunch', 35),
        Move.time('bird_dog', 35),
        Move.time('side_plank', 35),
        Move.time('leg_raise', 35),
      ],
    ),
    HomeWorkout(
      id: 'core_hard',
      name: 'Core, no mercy',
      blurb: 'Long levers and short rests. Keep your lower back pressed into the floor.',
      focus: WorkoutFocus.core,
      level: _hard,
      rounds: 3,
      restSec: 15,
      quiet: true,
      moves: [
        Move.time('hollow_hold', 35),
        Move.time('v_up', 35),
        Move.time('flutter_kicks', 35),
        Move.time('side_plank', 40),
        Move.time('leg_raise', 35),
        Move.time('plank', 60),
      ],
    ),
    HomeWorkout(
      id: 'morning',
      name: 'Morning wake-up',
      blurb: 'Loosens hips, back and shoulders. Easy enough to do in pyjamas.',
      focus: WorkoutFocus.mobility,
      level: _easy,
      rounds: 2,
      restSec: 10,
      quiet: true,
      moves: [
        Move.time('arm_circles', 30),
        Move.time('good_morning_bw', 30),
        Move.time('inchworm', 40),
        Move.time('bird_dog', 30),
        Move.time('glute_bridge', 30),
        Move.time('air_squat', 30),
      ],
    ),
    HomeWorkout(
      id: 'recovery',
      name: 'Rest-day reset',
      blurb: 'Gentle movement for the day after a hard session. Nothing here should hurt.',
      focus: WorkoutFocus.mobility,
      level: _easy,
      rounds: 2,
      restSec: 15,
      quiet: true,
      moves: [
        Move.time('dead_bug', 40),
        Move.time('glute_bridge', 40),
        Move.time('reverse_snow_angel', 40),
        Move.time('good_morning_bw', 40),
        Move.time('arm_circles', 40),
      ],
    ),
    HomeWorkout(
      id: 'burpee_100',
      name: 'Hundred burpees',
      blurb: 'Ten rounds of ten. Write the time down and beat it next month.',
      focus: WorkoutFocus.fullBody,
      level: _hard,
      rounds: 10,
      restSec: 30,
      moves: [Move.reps('burpee', 10)],
    ),
    // ------------------------------------------------------------- dumbbells
    HomeWorkout(
      id: 'db_full',
      name: 'Dumbbell full body',
      blurb: 'Six moves that cover everything with one pair of dumbbells.',
      focus: WorkoutFocus.fullBody,
      level: _mid,
      rounds: 3,
      restSec: 60,
      quiet: true,
      circuit: false,
      moves: [
        Move.reps('db_goblet_squat', 12, weightKg: 12),
        Move.reps('db_floor_press', 10, weightKg: 10),
        Move.reps('db_rdl', 12, weightKg: 12),
        Move.reps('db_row', 10, weightKg: 12),
        Move.reps('db_shoulder_press', 10, weightKg: 8),
        Move.time('plank', 45),
      ],
    ),
    HomeWorkout(
      id: 'db_arms',
      name: 'Dumbbell arms and shoulders',
      blurb: 'Light weights, short rests, big pump.',
      focus: WorkoutFocus.upper,
      level: _mid,
      rounds: 3,
      restSec: 30,
      quiet: true,
      moves: [
        Move.reps('db_shoulder_press', 10, weightKg: 8),
        Move.reps('hammer_curl', 12, weightKg: 8),
        Move.reps('db_overhead_extension', 12, weightKg: 8),
        Move.reps('lateral_raise', 15, weightKg: 4),
      ],
    ),
    HomeWorkout(
      id: 'db_legs',
      name: 'Dumbbell legs',
      blurb: 'Squat, hinge and lunge. Expect stairs to be interesting tomorrow.',
      focus: WorkoutFocus.lower,
      level: _mid,
      rounds: 4,
      restSec: 60,
      quiet: true,
      circuit: false,
      moves: [
        Move.reps('db_goblet_squat', 12, weightKg: 14),
        Move.reps('db_rdl', 12, weightKg: 14),
        Move.reps('walking_lunge', 12, weightKg: 8),
        Move.reps('calf_raise_bw', 20),
      ],
    ),
    // ------------------------------------------------------------ kettlebell
    HomeWorkout(
      id: 'kb_flow',
      name: 'Kettlebell engine',
      blurb: 'Swings between strength sets. One bell is enough.',
      focus: WorkoutFocus.fullBody,
      level: _mid,
      rounds: 4,
      restSec: 40,
      quiet: true,
      moves: [
        Move.reps('kb_swing', 15, weightKg: 12),
        Move.reps('kb_goblet_squat', 10, weightKg: 12),
        Move.reps('kb_row', 10, weightKg: 12),
        Move.reps('kb_press', 8, weightKg: 8),
      ],
    ),
    HomeWorkout(
      id: 'kb_swing_10',
      name: 'Ten-minute swings',
      blurb: 'Thirty seconds of swings, thirty off. Hips do the work, arms just hold on.',
      focus: WorkoutFocus.cardio,
      level: _hard,
      rounds: 10,
      restSec: 30,
      quiet: true,
      moves: [Move.time('kb_swing', 30)],
    ),
    // ------------------------------------------------------------------ band
    HomeWorkout(
      id: 'band_full',
      name: 'Band full body',
      blurb: 'Fits in a suitcase. Anchor the band in a closed door for the presses and rows.',
      focus: WorkoutFocus.fullBody,
      level: _easy,
      rounds: 3,
      restSec: 40,
      quiet: true,
      moves: [
        Move.reps('band_squat', 15),
        Move.reps('band_chest_press', 12),
        Move.reps('band_row', 15),
        Move.reps('band_rdl', 15),
        Move.reps('band_shoulder_press', 12),
      ],
    ),
    HomeWorkout(
      id: 'band_back',
      name: 'Band back and shoulders',
      blurb: 'High reps for the muscles that hold you upright.',
      focus: WorkoutFocus.upper,
      level: _easy,
      rounds: 3,
      restSec: 30,
      quiet: true,
      moves: [
        Move.reps('band_pulldown', 15),
        Move.reps('band_pull_apart', 15),
        Move.reps('band_face_pull', 15),
        Move.reps('band_lateral_raise', 15),
        Move.reps('band_curl', 15),
      ],
    ),
    // ---------------------------------------------------- bar and jump rope
    HomeWorkout(
      id: 'bar_strength',
      name: 'Doorway bar strength',
      blurb: 'Pulling strength at home. Lower yourself slowly if you cannot pull up yet.',
      focus: WorkoutFocus.upper,
      level: _hard,
      rounds: 4,
      restSec: 75,
      quiet: true,
      moves: [
        Move.reps('pullup', 6),
        Move.reps('pushup', 15),
        Move.reps('chin_up', 6),
        Move.reps('hanging_knee_raise', 10),
      ],
    ),
    HomeWorkout(
      id: 'rope',
      name: 'Rope and floor',
      blurb: 'A minute of skipping between floor moves.',
      focus: WorkoutFocus.cardio,
      level: _mid,
      rounds: 4,
      restSec: 20,
      moves: [
        Move.time('jump_rope', 60),
        Move.time('pushup', 30),
        Move.time('butt_kicks', 45),
        Move.time('air_squat', 30),
      ],
    ),
  ];

  static final _byId = {for (final w in all) w.id: w};

  static HomeWorkout? byId(String id) => _byId[id];

  static HomeWorkout _w(String id) => _byId[id]!;

  static final plans = <HomePlan>[
    HomePlan(
      id: 'start',
      name: 'Start from zero',
      blurb: 'Three short sessions a week for people who have not trained in months.',
      level: _easy,
      weeks: 4,
      pattern: [_w('first_day'), _w('core_10'), _w('quiet_full')],
    ),
    HomePlan(
      id: 'lean',
      name: 'Lean at home',
      blurb: 'Two cardio days and two strength days. Pair it with your calorie target.',
      level: _mid,
      weeks: 6,
      pattern: [_w('full_20'), _w('hiit_15'), _w('legs_glutes'), _w('tabata')],
    ),
    HomePlan(
      id: 'bodyweight',
      name: 'Bodyweight muscle',
      blurb: 'Upper, lower and core with nothing but a chair and a table.',
      level: _mid,
      weeks: 6,
      pattern: [_w('upper_no_gear'), _w('legs_glutes'), _w('push_home'), _w('core_hard')],
    ),
    HomePlan(
      id: 'quiet',
      name: 'Apartment plan',
      blurb: 'Four weeks without a single jump.',
      level: _easy,
      weeks: 4,
      pattern: [_w('quiet_full'), _w('back_posture'), _w('legs_glutes'), _w('core_10')],
    ),
    HomePlan(
      id: 'dumbbell',
      name: 'One pair of dumbbells',
      blurb: 'A full strength plan for a spare corner of a room.',
      level: _mid,
      weeks: 8,
      pattern: [_w('db_full'), _w('db_legs'), _w('db_arms')],
    ),
    HomePlan(
      id: 'travel',
      name: 'Hotel room',
      blurb: 'Two weeks with a band in your bag.',
      level: _easy,
      weeks: 2,
      pattern: [_w('band_full'), _w('seven'), _w('band_back')],
    ),
  ];

  static HomePlan? planById(String? id) {
    for (final p in plans) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// The best fits for what somebody asked for, closest first.
  ///
  /// Gear and noise are hard limits. Time and level only change the order,
  /// since a 22-minute workout is a fine answer to "I have 20 minutes".
  static List<HomeWorkout> find({
    required Set<Gear> owned,
    int? minutes,
    bool quiet = false,
    WorkoutFocus? focus,
    Difficulty? level,
  }) {
    final fits = [
      for (final w in all)
        if (w.canDoWith(owned) && (!quiet || w.quiet) && (focus == null || w.focus == focus)) w,
    ];
    double cost(HomeWorkout w) {
      final over = minutes == null ? 0 : w.minutes - minutes;
      return (over > 0 ? over * 2.0 : over * -1.0) +
          (level == null ? 0 : (w.level.index - level.index).abs() * 4.0) +
          // Gear you own is gear you would like to use.
          (w.gear.isEmpty && owned.isNotEmpty && !owned.hasGym ? 1.5 : 0);
    }

    final order = {for (final (i, w) in all.indexed) w.id: i};
    return fits..sort((a, b) {
      final c = cost(a).compareTo(cost(b));
      return c != 0 ? c : order[a.id]!.compareTo(order[b.id]!);
    });
  }
}
