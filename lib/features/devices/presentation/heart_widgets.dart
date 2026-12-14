import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/gd_card.dart';
import '../../../data/models/heart.dart';
import '../../../data/models/workout.dart';
import '../../profile/providers/profile_provider.dart';
import '../providers/heart_provider.dart';

/// Zone colours run from grey through pink to lime, so effort reads without
/// the words.
Color zoneColor(HeartZone z) => switch (z) {
  HeartZone.warmUp => AppColors.textLow,
  HeartZone.easy => AppColors.textMid,
  HeartZone.steady => AppColors.pinkInk.withValues(alpha: 0.55),
  HeartZone.hard => AppColors.pinkInk,
  HeartZone.max => AppColors.limeInk,
};

/// Live beats and zone during a workout. Nothing at all without a sensor.
class HeartChip extends ConsumerWidget {
  const HeartChip({super.key, required this.color});

  final Color color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final heart = ref.watch(heartProvider);
    if (heart.sensor == null || heart.link == SensorLink.off) return const SizedBox.shrink();
    final bpm = heart.bpm;
    final age = ref.watch(profileProvider.select((p) => p?.age)) ?? 30;
    final zone = bpm == null ? null : HeartMath.zone(bpm, HeartMath.maxFor(age));
    return Semantics(
      label: bpm == null ? heart.status : 'Heart rate $bpm, ${zone!.label}',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            bpm == null ? Icons.bluetooth_searching_rounded : Icons.favorite_rounded,
            size: 18,
            color: color,
          ),
          Gap.w8,
          if (bpm == null)
            Text('Finding your sensor', style: AppType.body(14, c: color))
          else ...[
            Text('$bpm', style: AppType.metric(20, c: color)),
            Gap.w8,
            Text(
              zone!.label,
              style: AppType.body(14, w: FontWeight.w700, c: color),
            ),
          ],
        ],
      ),
    );
  }
}

/// Average, peak and time in each zone for a finished workout.
class HeartCard extends StatelessWidget {
  const HeartCard({super.key, required this.session});

  final WorkoutSession session;

  @override
  Widget build(BuildContext context) {
    final h = session.heart;
    if (h == null) return const SizedBox.shrink();
    final total = h.zoneSeconds.fold(0, (a, b) => a + b);
    final hardest = HeartZone.values.lastWhere(
      (z) => total > 0 && h.zoneSeconds[z.index] / total >= 0.1,
      orElse: () => HeartZone.warmUp,
    );
    return GdCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Icon(Icons.favorite_rounded, size: 22, color: AppColors.pinkInk),
              Gap.w12,
              Text('${h.avg}', style: AppType.metric(30)),
              Padding(
                padding: const EdgeInsets.only(left: Gap.xs, bottom: 4),
                child: Text('average', style: AppType.body(13, c: AppColors.textMid)),
              ),
              Gap.w24,
              Text('${h.max}', style: AppType.metric(30)),
              Padding(
                padding: const EdgeInsets.only(left: Gap.xs, bottom: 4),
                child: Text('peak', style: AppType.body(13, c: AppColors.textMid)),
              ),
            ],
          ),
          Gap.h16,
          if (total > 0) ZoneBar(seconds: h.zoneSeconds),
          Gap.h12,
          Text(
            'You worked up to ${hardest.label.toLowerCase()}. '
            '${h.source.isEmpty ? '' : 'Measured by ${h.source}.'}',
            style: AppType.body(13, h: 1.4, c: AppColors.textMid),
          ),
        ],
      ),
    );
  }
}

class ZoneBar extends StatelessWidget {
  const ZoneBar({super.key, required this.seconds});

  final List<int> seconds;

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final z in HeartZone.values)
        if (seconds[z.index] >= 30) z,
    ];
    if (shown.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: Row(
            children: [
              for (final (i, z) in shown.indexed)
                Expanded(
                  flex: seconds[z.index],
                  child: Container(
                    height: 12,
                    margin: EdgeInsets.only(right: i == shown.length - 1 ? 0 : 2),
                    color: zoneColor(z),
                  ),
                ),
            ],
          ),
        ),
        Gap.h12,
        Wrap(
          spacing: Gap.lg,
          runSpacing: Gap.xs,
          children: [
            for (final z in shown)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(color: zoneColor(z), shape: BoxShape.circle),
                  ),
                  Gap.w8,
                  Text(
                    '${z.label}, ${_time(seconds[z.index])}',
                    style: AppType.body(12.5, c: AppColors.textMid),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }

  static String _time(int s) => s < 90 ? '$s s' : '${(s / 60).round()} min';
}
