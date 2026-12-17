import '../models/exercise.dart';
import '../models/skill_ladder.dart';

/// The bodyweight skill ladders. Targets follow the usual calisthenics rule of
/// thumb: own a step for three clean sets before the next one is worth trying.
abstract final class LadderSeed {
  static const all = <SkillLadder>[
    SkillLadder(
      id: 'pushup',
      name: 'Push-up',
      blurb:
          'From your knees to one arm. The chest, shoulders and triceps, with nothing but the floor.',
      steps: [
        LadderStep('knee_pushup', 12),
        LadderStep('pushup', 12),
        LadderStep('decline_pushup', 10),
        LadderStep('archer_pushup', 6),
        LadderStep('one_arm_pushup', 3),
      ],
    ),
    SkillLadder(
      id: 'squat',
      name: 'Squat',
      blurb:
          'Both legs, then one. Ends with the pistol squat, which needs strength, balance and mobility.',
      steps: [
        LadderStep('air_squat', 20),
        LadderStep('reverse_lunge', 12),
        LadderStep('bulgarian_split_squat', 10),
        LadderStep('pistol_squat', 5),
      ],
    ),
    SkillLadder(
      id: 'pull',
      name: 'Pull-up',
      blurb: 'Rows under a table until you can hang and pull your chin over a bar.',
      needs: Gear.pullupBar,
      steps: [
        LadderStep('table_row', 12),
        LadderStep('dead_hang', 30, hold: true),
        LadderStep('chin_up', 5),
        LadderStep('pullup', 8),
      ],
    ),
    SkillLadder(
      id: 'core',
      name: 'Core',
      blurb: 'From slow, controlled holds to lifting your legs to a bar.',
      steps: [
        LadderStep('dead_bug', 12),
        LadderStep('plank', 45, hold: true),
        LadderStep('hollow_hold', 30, hold: true),
        LadderStep('v_up', 12),
        LadderStep('hanging_knee_raise', 10),
      ],
    ),
  ];

  static SkillLadder? byId(String id) => all.where((l) => l.id == id).firstOrNull;
}
