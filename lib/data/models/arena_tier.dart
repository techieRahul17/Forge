import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// The trophy ladder — FORGE's long-game progression.
///
/// Modelled on a card-battler ladder: you climb by *doing the work*, every
/// arena is a named place with its own colours and emblem, and each promotion
/// hands out a reward. Unlike a card battler there is no matchmaking luck —
/// trophies come only from logged training, so the ladder is a mirror of the
/// user's consistency.
///
/// Trophies can fall (breaking a streak costs you), which is what keeps the
/// ladder tense rather than a one-way counter.
enum ForgeArena {
  rookieYard,
  ironAlley,
  chalkPit,
  steelFoundry,
  emberForge,
  titanColosseum,
  olympus,
}

extension ForgeArenaX on ForgeArena {
  String get label => switch (this) {
        ForgeArena.rookieYard => 'Rookie Yard',
        ForgeArena.ironAlley => 'Iron Alley',
        ForgeArena.chalkPit => 'Chalk Pit',
        ForgeArena.steelFoundry => 'Steel Foundry',
        ForgeArena.emberForge => 'Ember Forge',
        ForgeArena.titanColosseum => 'Titan Colosseum',
        ForgeArena.olympus => 'Olympus',
      };

  /// One line of flavour, shown under the arena name on the ladder.
  String get blurb => switch (this) {
        ForgeArena.rookieYard => 'Cold iron and good intentions. Everyone starts here.',
        ForgeArena.ironAlley => 'You show up now. The bar has stopped arguing.',
        ForgeArena.chalkPit => 'Chalk on the hands, numbers on the board.',
        ForgeArena.steelFoundry => 'Built, not born. The work is the whole point.',
        ForgeArena.emberForge => 'Running hot. People have started asking what you do.',
        ForgeArena.titanColosseum => 'Very few get here. Fewer stay.',
        ForgeArena.olympus => 'The ceiling, and you are standing on it.',
      };

  /// Trophies required to enter this arena.
  int get gate => switch (this) {
        ForgeArena.rookieYard => 0,
        ForgeArena.ironAlley => 400,
        ForgeArena.chalkPit => 900,
        ForgeArena.steelFoundry => 1600,
        ForgeArena.emberForge => 2500,
        ForgeArena.titanColosseum => 3800,
        ForgeArena.olympus => 5500,
      };

  /// Two-stop identity gradient — drives the badge, the banner and the logo
  /// re-tint on the ladder card.
  List<Color> get colors => switch (this) {
        ForgeArena.rookieYard => const [Color(0xFF9AA2B6), Color(0xFF5F6779)],
        ForgeArena.ironAlley => const [Color(0xFF7FB2FF), Color(0xFF3457B2)],
        ForgeArena.chalkPit => const [AppColors.volt, Color(0xFF6FA800)],
        ForgeArena.steelFoundry => const [AppColors.aqua, Color(0xFF12857A)],
        ForgeArena.emberForge => const [Color(0xFFFFB03C), AppColors.emberDeep],
        ForgeArena.titanColosseum => const [Color(0xFFC08BFF), AppColors.plasmaDeep],
        ForgeArena.olympus => const [Color(0xFFFFE59A), Color(0xFFD79A16)],
      };

  Color get accent => colors.first;

  IconData get icon => switch (this) {
        ForgeArena.rookieYard => Icons.spa_rounded,
        ForgeArena.ironAlley => Icons.fitness_center_rounded,
        ForgeArena.chalkPit => Icons.back_hand_rounded,
        ForgeArena.steelFoundry => Icons.factory_rounded,
        ForgeArena.emberForge => Icons.local_fire_department_rounded,
        ForgeArena.titanColosseum => Icons.shield_rounded,
        ForgeArena.olympus => Icons.auto_awesome_rounded,
      };

  ForgeArena? get next {
    final i = index + 1;
    return i < ForgeArena.values.length ? ForgeArena.values[i] : null;
  }

  bool get isTop => next == null;

  /// Cheat days handed out on promotion. Climbing gets harder, so the higher
  /// arenas pay better — the reward has to keep pace with the effort.
  int get cheatDayReward => switch (this) {
        ForgeArena.rookieYard => 0,
        ForgeArena.ironAlley || ForgeArena.chalkPit => 1,
        ForgeArena.steelFoundry || ForgeArena.emberForge => 2,
        ForgeArena.titanColosseum || ForgeArena.olympus => 3,
      };

  /// The arena a given trophy count lands in.
  static ForgeArena forTrophies(int trophies) => ForgeArena.values.lastWhere(
        (a) => trophies >= a.gate,
        orElse: () => ForgeArena.rookieYard,
      );
}

/// Where the user sits on the ladder right now.
class LadderStanding {
  const LadderStanding({
    required this.trophies,
    required this.arena,
    required this.best,
  });

  final int trophies;
  final ForgeArena arena;

  /// Highest arena ever reached — the ladder shows it as a ghost marker so a
  /// dip never erases the fact that you got there.
  final ForgeArena best;

  ForgeArena? get next => arena.next;

  /// 0..1 through the current arena toward the next gate.
  double get progress {
    final n = next;
    if (n == null) return 1;
    final span = n.gate - arena.gate;
    return span <= 0 ? 1 : ((trophies - arena.gate) / span).clamp(0.0, 1.0);
  }

  int get toNext => next == null ? 0 : (next!.gate - trophies).clamp(0, 1 << 30);
}

/// A single line in the trophy breakdown, so the ladder can explain *why* the
/// number is what it is instead of showing an opaque score.
class TrophySource {
  const TrophySource(this.label, this.points, this.icon);
  final String label;
  final int points;
  final IconData icon;
}
