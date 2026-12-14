import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/gd_card.dart';
import '../../../data/models/arena_tier.dart';
import '../../rewards/providers/rewards_provider.dart';
import 'game_widgets.dart';

/// Ends every session the same way: what it earned and what is next.
class TrophiesEarned extends ConsumerWidget {
  const TrophiesEarned({super.key, required this.sessionId});

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final earned = ref.watch(trophiesEarnedProvider(sessionId));
    final standing = ref.watch(ladderStandingProvider);
    final next = standing.next;
    if (earned <= 0) return const SizedBox.shrink();
    return GdCard(
      child: Row(
        children: [
          Medal.arena(standing.arena, size: 56),
          Gap.w16,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Trophies(earned, size: 26, gained: true),
                Gap.h8,
                GameBar(standing.progress, height: 6),
                Gap.h8,
                Text(
                  next == null
                      ? 'Top of the ladder'
                      : '${Fmt.int0(standing.toNext)} more to ${next.label}',
                  style: AppType.body(13, c: AppColors.textMid),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
