import 'package:flutter/material.dart';

import 'arena_tier.dart';

/// The stat an achievement watches. Every one of these is derivable from data
/// the app already logs, so nothing here can be earned by tapping a button.
enum AchieveMetric {
  workouts,
  streak,
  volumeKg,
  caloriesBurned,
  sets,
  minutes,
  proteinDays,
  weighIns,
  routines,
  personalRecords,
  arena,
  distanceKm;

  BadgeGroup get group => switch (this) {
    workouts || streak || minutes => BadgeGroup.showingUp,
    volumeKg || sets || personalRecords => BadgeGroup.strength,
    distanceKm || caloriesBurned => BadgeGroup.engine,
    proteinDays || weighIns || routines => BadgeGroup.habits,
    arena => BadgeGroup.ladder,
  };
}

/// Shelves of the badge cabinet.
enum BadgeGroup {
  showingUp('Showing up'),
  strength('Strength'),
  engine('Engine'),
  habits('Good habits'),
  ladder('The ladder');

  const BadgeGroup(this.label);
  final String label;
}

enum AchieveTier { bronze, silver, gold, platinum }

extension AchieveTierX on AchieveTier {
  String get label => switch (this) {
    AchieveTier.bronze => 'Iron',
    AchieveTier.silver => 'Steel',
    AchieveTier.gold => 'Ember',
    AchieveTier.platinum => 'Forged',
  };

  Color get color => switch (this) {
    AchieveTier.bronze => Metals.iron,
    AchieveTier.silver => Metals.steel,
    AchieveTier.gold => Metals.ember,
    AchieveTier.platinum => Metals.forged,
  };

  /// Cheat **meals** paid out when the badge unlocks. Cheat *days* are reserved
  /// for arena promotions — the two rewards stay on different loops so a good
  /// week feels different from a good month.
  int get cheatMeals => switch (this) {
    AchieveTier.bronze => 1,
    AchieveTier.silver => 1,
    AchieveTier.gold => 2,
    AchieveTier.platinum => 3,
  };
}

class Achievement {
  const Achievement({
    required this.id,
    required this.title,
    required this.description,
    required this.metric,
    required this.goal,
    required this.tier,
    required this.icon,
  });

  final String id;
  final String title;
  final String description;
  final AchieveMetric metric;
  final double goal;
  final AchieveTier tier;
  final IconData icon;

  /// Every badge in the game, grouped loosely by loop: showing up, lifting
  /// heavy, eating right, and climbing.
  static const catalog = <Achievement>[
    // ---- Showing up ----
    Achievement(
      id: 'first_rep',
      title: 'First Rep',
      description: 'Finish your first workout.',
      metric: AchieveMetric.workouts,
      goal: 1,
      tier: AchieveTier.bronze,
      icon: Icons.play_arrow_rounded,
    ),
    Achievement(
      id: 'ten_sessions',
      title: 'Regular',
      description: 'Finish 10 workouts.',
      metric: AchieveMetric.workouts,
      goal: 10,
      tier: AchieveTier.bronze,
      icon: Icons.event_repeat_rounded,
    ),
    Achievement(
      id: 'fifty_sessions',
      title: 'Fixture',
      description: 'Finish 50 workouts.',
      metric: AchieveMetric.workouts,
      goal: 50,
      tier: AchieveTier.silver,
      icon: Icons.calendar_month_rounded,
    ),
    Achievement(
      id: 'twohundred_sessions',
      title: 'Institution',
      description: 'Finish 200 workouts.',
      metric: AchieveMetric.workouts,
      goal: 200,
      tier: AchieveTier.gold,
      icon: Icons.workspace_premium_rounded,
    ),

    // ---- Streaks ----
    Achievement(
      id: 'streak_3',
      title: 'Warm',
      description: 'Train 3 days in a row.',
      metric: AchieveMetric.streak,
      goal: 3,
      tier: AchieveTier.bronze,
      icon: Icons.local_fire_department_rounded,
    ),
    Achievement(
      id: 'streak_7',
      title: 'Alight',
      description: 'Hold a 7-day streak.',
      metric: AchieveMetric.streak,
      goal: 7,
      tier: AchieveTier.silver,
      icon: Icons.whatshot_rounded,
    ),
    Achievement(
      id: 'streak_30',
      title: 'Furnace',
      description: 'Hold a 30-day streak.',
      metric: AchieveMetric.streak,
      goal: 30,
      tier: AchieveTier.gold,
      icon: Icons.bolt_rounded,
    ),
    Achievement(
      id: 'streak_100',
      title: 'Eternal Flame',
      description: 'Hold a 100-day streak.',
      metric: AchieveMetric.streak,
      goal: 100,
      tier: AchieveTier.platinum,
      icon: Icons.auto_awesome_rounded,
    ),

    // ---- Volume ----
    Achievement(
      id: 'vol_10k',
      title: 'Ten Tonnes',
      description: 'Lift 10,000 kg in total.',
      metric: AchieveMetric.volumeKg,
      goal: 10000,
      tier: AchieveTier.bronze,
      icon: Icons.fitness_center_rounded,
    ),
    Achievement(
      id: 'vol_100k',
      title: 'Heavy Industry',
      description: 'Lift 100,000 kg in total.',
      metric: AchieveMetric.volumeKg,
      goal: 100000,
      tier: AchieveTier.silver,
      icon: Icons.precision_manufacturing_rounded,
    ),
    Achievement(
      id: 'vol_500k',
      title: 'Half a Million',
      description: 'Lift 500,000 kg in total.',
      metric: AchieveMetric.volumeKg,
      goal: 500000,
      tier: AchieveTier.gold,
      icon: Icons.landscape_rounded,
    ),
    Achievement(
      id: 'vol_1m',
      title: 'Seven Figures',
      description: 'Lift 1,000,000 kg in total.',
      metric: AchieveMetric.volumeKg,
      goal: 1000000,
      tier: AchieveTier.platinum,
      icon: Icons.public_rounded,
    ),

    // ---- Personal records ----
    Achievement(
      id: 'pr_1',
      title: 'New Best',
      description: 'Set your first personal record.',
      metric: AchieveMetric.personalRecords,
      goal: 1,
      tier: AchieveTier.bronze,
      icon: Icons.trending_up_rounded,
    ),
    Achievement(
      id: 'pr_10',
      title: 'Record Holder',
      description: 'Set 10 personal records.',
      metric: AchieveMetric.personalRecords,
      goal: 10,
      tier: AchieveTier.silver,
      icon: Icons.emoji_events_rounded,
    ),
    Achievement(
      id: 'pr_50',
      title: 'Rewriting the Book',
      description: 'Set 50 personal records.',
      metric: AchieveMetric.personalRecords,
      goal: 50,
      tier: AchieveTier.gold,
      icon: Icons.military_tech_rounded,
    ),

    // ---- Work done ----
    Achievement(
      id: 'sets_500',
      title: 'Five Hundred Sets',
      description: 'Complete 500 working sets.',
      metric: AchieveMetric.sets,
      goal: 500,
      tier: AchieveTier.silver,
      icon: Icons.repeat_rounded,
    ),
    Achievement(
      id: 'minutes_1000',
      title: 'Time Served',
      description: 'Spend 1,000 minutes training.',
      metric: AchieveMetric.minutes,
      goal: 1000,
      tier: AchieveTier.silver,
      icon: Icons.timer_rounded,
    ),
    Achievement(
      id: 'burn_25k',
      title: 'Incinerator',
      description: 'Burn 25,000 kcal in training.',
      metric: AchieveMetric.caloriesBurned,
      goal: 25000,
      tier: AchieveTier.gold,
      icon: Icons.local_fire_department_rounded,
    ),

    // ---- Distance ----
    Achievement(
      id: 'dist_10',
      title: 'Out the Door',
      description: 'Cover 10 km in total.',
      metric: AchieveMetric.distanceKm,
      goal: 10,
      tier: AchieveTier.bronze,
      icon: Icons.directions_run_rounded,
    ),
    Achievement(
      id: 'dist_100',
      title: 'Hundred Up',
      description: 'Cover 100 km in total.',
      metric: AchieveMetric.distanceKm,
      goal: 100,
      tier: AchieveTier.silver,
      icon: Icons.route_rounded,
    ),
    Achievement(
      id: 'dist_1000',
      title: 'Across the Map',
      description: 'Cover 1,000 km in total.',
      metric: AchieveMetric.distanceKm,
      goal: 1000,
      tier: AchieveTier.gold,
      icon: Icons.explore_rounded,
    ),

    // ---- Nutrition ----
    Achievement(
      id: 'protein_3',
      title: 'Macro Aware',
      description: 'Hit your protein target on 3 days.',
      metric: AchieveMetric.proteinDays,
      goal: 3,
      tier: AchieveTier.bronze,
      icon: Icons.egg_alt_rounded,
    ),
    Achievement(
      id: 'protein_7',
      title: 'Fed Properly',
      description: 'Hit your protein target 7 days running.',
      metric: AchieveMetric.proteinDays,
      goal: 7,
      tier: AchieveTier.silver,
      icon: Icons.restaurant_rounded,
    ),

    // ---- Tracking ----
    Achievement(
      id: 'weigh_1',
      title: 'On the Scales',
      description: 'Log your first weigh-in.',
      metric: AchieveMetric.weighIns,
      goal: 1,
      tier: AchieveTier.bronze,
      icon: Icons.monitor_weight_rounded,
    ),
    Achievement(
      id: 'weigh_12',
      title: 'Measured',
      description: 'Log 12 weigh-ins.',
      metric: AchieveMetric.weighIns,
      goal: 12,
      tier: AchieveTier.silver,
      icon: Icons.insights_rounded,
    ),
    Achievement(
      id: 'routines_3',
      title: 'Programmed',
      description: 'Build 3 routines of your own.',
      metric: AchieveMetric.routines,
      goal: 3,
      tier: AchieveTier.bronze,
      icon: Icons.list_alt_rounded,
    ),

    // ---- Ladder ----
    Achievement(
      id: 'arena_chalk',
      title: 'Chalked Up',
      description: 'Reach the Chalk Pit.',
      metric: AchieveMetric.arena,
      goal: 2,
      tier: AchieveTier.silver,
      icon: Icons.back_hand_rounded,
    ),
    Achievement(
      id: 'arena_ember',
      title: 'Running Hot',
      description: 'Reach the Ember Forge.',
      metric: AchieveMetric.arena,
      goal: 4,
      tier: AchieveTier.gold,
      icon: Icons.whatshot_rounded,
    ),
    Achievement(
      id: 'arena_olympus',
      title: 'Olympian',
      description: 'Reach Olympus.',
      metric: AchieveMetric.arena,
      goal: 6,
      tier: AchieveTier.platinum,
      icon: Icons.auto_awesome_rounded,
    ),
  ];

  static Achievement? byId(String id) {
    for (final a in catalog) {
      if (a.id == id) return a;
    }
    return null;
  }
}

/// An achievement paired with the user's live value for its metric.
class AchieveProgress {
  const AchieveProgress({required this.achievement, required this.value, this.unlockedAt});

  final Achievement achievement;
  final double value;
  final DateTime? unlockedAt;

  bool get unlocked => unlockedAt != null;
  double get fraction => achievement.goal <= 0 ? 1 : (value / achievement.goal).clamp(0.0, 1.0);

  /// Remaining, formatted for the badge subtitle.
  double get remaining => (achievement.goal - value).clamp(0, double.infinity);
}
