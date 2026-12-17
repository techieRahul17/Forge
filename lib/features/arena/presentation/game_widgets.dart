import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../body/providers/body_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../data/models/achievement.dart';
import '../../../data/models/arena_tier.dart';
import '../../../data/models/rewards.dart';
import '../../../data/models/social.dart';
import '../../../services/avatar/avatar_view.dart';
import '../../profile/providers/profile_provider.dart';

/// The parts every game screen is built from.
///
/// The rules they share, so the arena, badges, rooms and celebrations read as
/// one system:
///
///  * Anything you can earn is a hexagon medal, in one of four metals.
///  * Lime is yours: your rank, your progress, your trophies.
///  * Pink is what pushes back or feeds you: deadlines and cheats.
///  * Rivals are white and grey. They never borrow your colour.

/// A hexagon plate with an icon on it.
///
/// Earned medals are solid metal. Locked ones are a dark plate whose edge fills
/// with the metal as you get closer, so the shape itself is the progress bar.
class Medal extends StatelessWidget {
  const Medal({
    super.key,
    required this.icon,
    required this.metal,
    this.rim,
    this.earned = true,
    this.progress = 0,
    this.size = 56,
  });

  Medal.badge(AchieveProgress p, {super.key, this.size = 56})
    : icon = p.achievement.icon,
      metal = p.achievement.tier.color,
      rim = null,
      earned = p.unlocked,
      progress = p.fraction;

  Medal.arena(ForgeArena arena, {super.key, this.earned = true, this.progress = 0, this.size = 56})
    : icon = arena.icon,
      metal = arena.accent,
      rim = arena.colors.last;

  final IconData icon;
  final Color metal;

  /// A second line around the plate. Arenas have one, badges do not.
  final Color? rim;
  final bool earned;

  /// 0..1, only drawn while locked.
  final double progress;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(
      painter: _MedalPainter(
        metal: earned ? metal : AppColors.ink(metal),
        rim: rim,
        earned: earned,
        progress: progress.clamp(0, 1),
        plate: AppColors.surfaceHi,
        track: AppColors.stroke,
        edge: !AppColors.isDark,
      ),
      child: Center(
        child: Icon(
          icon,
          size: size * 0.42,
          color: earned ? AppColors.on(metal) : AppColors.textLow,
        ),
      ),
    ),
  );
}

class _MedalPainter extends CustomPainter {
  const _MedalPainter({
    required this.metal,
    required this.rim,
    required this.earned,
    required this.progress,
    required this.plate,
    required this.track,
    required this.edge,
  });

  final Color metal;
  final Color? rim;
  final bool earned;
  final double progress;
  final Color plate;
  final Color track;

  /// White metal on a white page needs an outline.
  final bool edge;

  static Path _hex(Offset c, double r) {
    final p = Path();
    for (var i = 0; i < 6; i++) {
      final a = -math.pi / 2 + i * math.pi / 3;
      final o = c + Offset(math.cos(a), math.sin(a)) * r;
      i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
    }
    return p..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final line = math.max(2.0, r * 0.09);
    Paint stroke(Color color) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = line
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = color;

    final outer = _hex(c, r - line / 2);
    if (earned) {
      final rim = this.rim;
      if (rim == null) {
        canvas.drawPath(_hex(c, r), Paint()..color = metal);
      } else {
        canvas
          ..drawPath(outer, stroke(rim))
          ..drawPath(_hex(c, r - line * 2.2), Paint()..color = metal);
      }
      if (edge) canvas.drawPath(outer, stroke(Colors.black26)..strokeWidth = 1);
      return;
    }
    canvas
      ..drawPath(_hex(c, r - line), Paint()..color = plate)
      ..drawPath(outer, stroke(track));
    if (progress > 0) {
      final m = outer.computeMetrics().first;
      canvas.drawPath(m.extractPath(0, m.length * progress), stroke(metal));
    }
  }

  @override
  bool shouldRepaint(_MedalPainter old) =>
      old.metal != metal ||
      old.rim != rim ||
      old.earned != earned ||
      old.progress != progress ||
      old.plate != plate ||
      old.edge != edge;
}

/// The one progress bar. Lime because it is always your progress.
class GameBar extends StatelessWidget {
  const GameBar(this.value, {super.key, this.height = 8, this.color, this.track});

  final double value;
  final double height;
  final Color? color;
  final Color? track;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(99),
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.isNaN ? 0 : value.clamp(0, 1)),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 500),
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => LinearProgressIndicator(
        value: v,
        minHeight: height,
        color: color ?? AppColors.limeInk,
        backgroundColor: track ?? AppColors.stroke,
      ),
    ),
  );
}

/// A trophy count.
class Trophies extends StatelessWidget {
  const Trophies(this.count, {super.key, this.size = 20, this.color, this.gained = false});

  final int count;
  final double size;
  final Color? color;

  /// Shows a plus sign.
  final bool gained;

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppColors.limeInk;
    return Semantics(
      label: '$count trophies',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.emoji_events_rounded, size: size * 0.85, color: c),
          SizedBox(width: size * 0.22),
          Text('${gained ? '+' : ''}${Fmt.int0(count)}', style: AppType.metric(size, c: c)),
        ],
      ),
    );
  }
}

/// Your place in a room: lime when you lead, quiet otherwise.
class RankTag extends StatelessWidget {
  const RankTag(this.rank, {super.key});

  final int rank;

  @override
  Widget build(BuildContext context) => rank == 1
      ? const GdBadge('1st', solid: true)
      : GdBadge(ordinal(rank), color: AppColors.textHi);
}

String ordinal(int n) {
  final teen = n % 100 >= 11 && n % 100 <= 13;
  return '$n${teen ? 'th' : switch (n % 10) {
          1 => 'st',
          2 => 'nd',
          3 => 'rd',
          _ => 'th',
        }}';
}

extension CheatKindLook on CheatKind {
  IconData get icon =>
      this == CheatKind.day ? Icons.celebration_rounded : Icons.local_pizza_rounded;

  /// "2 cheat meals"
  String counted(int n) => '$n ${label.toLowerCase()}${n == 1 ? '' : 's'}';
}

/// What something pays out: "+2 cheat meals".
class Payout extends StatelessWidget {
  const Payout(this.kind, this.count, {super.key, this.size = 13});

  final CheatKind kind;
  final int count;
  final double size;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(kind.icon, size: size * 1.15, color: AppColors.pinkInk),
      const SizedBox(width: 5),
      Flexible(
        child: Text(
          '+${kind.counted(count)}',
          overflow: TextOverflow.ellipsis,
          style: AppType.body(size, w: FontWeight.w700, c: AppColors.pinkInk),
        ),
      ),
    ],
  );
}

/// Your own face, the same one as on your profile, in a small circle.
class MyAvatarChip extends ConsumerWidget {
  const MyAvatarChip({super.key, this.size = 44});

  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final spec = ref.watch(avatarSpecProvider);
    final dpId = ref.watch(profileProvider.select((p) => p?.dpId)) ?? '';
    return dpId == bodyDpId
        ? AvatarChip(spec: spec, seed: 1, size: size)
        : ForgeAvatar(spec: spec, dpId: dpId, size: size, animated: false);
  }
}

/// One line of a leaderboard. The same row on the arena tab and in the room.
class BoardRow extends StatelessWidget {
  const BoardRow({
    super.key,
    required this.rank,
    required this.member,
    required this.metric,
    required this.top,
    this.dense = false,
  });

  final int rank;
  final ArenaMember member;
  final ChallengeMetric metric;

  /// The leader's score, which fills the bar.
  final double top;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final me = member.isMe;
    final ink = me ? AppColors.limeInk : AppColors.textHi;
    final avatar = dense ? 28.0 : 40.0;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: dense ? 5 : Gap.sm),
      child: Row(
        children: [
          SizedBox(
            width: dense ? 22 : 28,
            child: Text(
              '$rank',
              style: AppType.metric(
                dense ? 15 : 18,
                c: me
                    ? AppColors.limeInk
                    : rank <= 3
                    ? AppColors.textHi
                    : AppColors.textLow,
              ),
            ),
          ),
          if (me) MyAvatarChip(size: avatar) else AvatarChip(seed: member.avatarSeed, size: avatar),
          Gap.w12,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        me ? 'You' : member.name,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.body(
                          dense ? 14 : 15,
                          w: me ? FontWeight.w800 : FontWeight.w600,
                          c: ink,
                        ),
                      ),
                    ),
                    Gap.w8,
                    Text(
                      metric.show(member.score),
                      style: AppType.body(dense ? 13 : 14, w: FontWeight.w700, c: ink),
                    ),
                  ],
                ),
                if (!dense) ...[
                  const SizedBox(height: 6),
                  GameBar(
                    top <= 0 ? 0 : member.score / top,
                    height: 5,
                    color: me ? null : AppColors.textLow,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
