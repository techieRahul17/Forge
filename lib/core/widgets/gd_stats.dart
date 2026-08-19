import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'gd_card.dart';

/// A labelled metric: big number, small caps label, optional delta.
class GdStatTile extends StatelessWidget {
  const GdStatTile({
    super.key,
    required this.label,
    required this.value,
    this.unit,
    this.delta,
    this.icon,
    this.accent,
    this.onTap,
    this.dense = false,
  });

  final String label;
  final String value;
  final String? unit;

  /// Signed change since the comparison window, e.g. `+2.4 kg`.
  final String? delta;

  final IconData? icon;
  final Color? accent;
  final VoidCallback? onTap;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final tint = accent ?? AppColors.volt;
    final positive = delta != null && delta!.startsWith('+');

    return GdCard(
      onTap: onTap,
      padding: EdgeInsets.all(dense ? Gap.md : Gap.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 14, color: tint),
                Gap.w4,
              ],
              Expanded(
                child: Text(label.toUpperCase(),
                    style: AppType.overline(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
          SizedBox(height: dense ? Gap.sm : Gap.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: Text(
                  value,
                  style: AppType.metric(dense ? 22 : 28,
                      c: Theme.of(context).colorScheme.onSurface),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (unit != null) ...[
                Gap.w4,
                Text(unit!, style: AppType.body(12, w: FontWeight.w600, c: AppColors.textMid)),
              ],
            ],
          ),
          if (delta != null) ...[
            Gap.h4,
            Text(
              delta!,
              style: AppType.body(11.5,
                  w: FontWeight.w700,
                  c: positive ? AppColors.volt : AppColors.rose),
            ),
          ],
        ],
      ),
    );
  }
}

/// Circular progress ring — the daily calorie/protein dials.
class GdProgressRing extends StatelessWidget {
  const GdProgressRing({
    super.key,
    required this.progress,
    this.size = 140,
    this.strokeWidth = 12,
    this.color = AppColors.volt,
    this.trackColor,
    this.child,
    this.startAngle = -math.pi / 2,
  });

  /// 0..1+ — values above 1 draw a second overshoot arc in a warning tint.
  final double progress;

  final double size;
  final double strokeWidth;
  final Color color;
  final Color? trackColor;
  final Widget? child;
  final double startAngle;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size.square(size),
            painter: _RingPainter(
              progress: progress,
              strokeWidth: strokeWidth,
              color: color,
              track: trackColor ?? Theme.of(context).colorScheme.outline,
              startAngle: startAngle,
            ),
          ),
          ?child,
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.progress,
    required this.strokeWidth,
    required this.color,
    required this.track,
    required this.startAngle,
  });

  final double progress;
  final double strokeWidth;
  final Color color;
  final Color track;
  final double startAngle;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final inset = rect.deflate(strokeWidth / 2);

    canvas.drawArc(
      inset,
      0,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..color = track,
    );

    final sweep = progress.clamp(0.0, 1.0) * math.pi * 2;
    if (sweep > 0) {
      canvas.drawArc(
        inset,
        startAngle,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round
          ..shader = SweepGradient(
            startAngle: startAngle,
            endAngle: startAngle + math.pi * 2,
            colors: [color.withValues(alpha: 0.65), color],
          ).createShader(inset),
      );
    }

    // Overshoot: anything past 100% rides on top in the warning tint.
    if (progress > 1) {
      canvas.drawArc(
        inset,
        startAngle,
        ((progress - 1).clamp(0.0, 1.0)) * math.pi * 2,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth * 0.55
          ..strokeCap = StrokeCap.round
          ..color = AppColors.rose,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.progress != progress || old.color != color || old.track != track;
}

/// Horizontal macro bar (protein / carbs / fat) with a target marker.
class GdMacroBar extends StatelessWidget {
  const GdMacroBar({
    super.key,
    required this.label,
    required this.value,
    required this.target,
    required this.color,
    this.unit = 'g',
  });

  final String label;
  final double value;
  final double target;
  final Color color;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final pct = target <= 0 ? 0.0 : (value / target).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(label, style: AppType.body(12.5, w: FontWeight.w600)),
            const Spacer(),
            Text(
              '${value.round()} / ${target.round()} $unit',
              style: AppType.body(12, w: FontWeight.w600, c: AppColors.textMid),
            ),
          ],
        ),
        Gap.h8,
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: Stack(
            children: [
              Container(height: 8, color: Theme.of(context).colorScheme.outline),
              LayoutBuilder(
                builder: (context, c) => AnimatedContainer(
                  duration: const Duration(milliseconds: 450),
                  curve: Curves.easeOutCubic,
                  height: 8,
                  width: c.maxWidth * pct,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [color.withValues(alpha: 0.7), color],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Section title with an optional trailing action.
class GdSectionHeader extends StatelessWidget {
  const GdSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.action,
    this.onAction,
  });

  final String title;
  final String? subtitle;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.headlineSmall),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: Theme.of(context).textTheme.bodySmall),
                ],
              ],
            ),
          ),
          if (action != null)
            TextButton(
              onPressed: onAction,
              child: Text(action!,
                  style: AppType.body(13, w: FontWeight.w700, c: AppColors.voltInk)),
            ),
        ],
      ),
    );
  }
}

/// Placeholder shown when a list has nothing in it yet.
class GdEmptyState extends StatelessWidget {
  const GdEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Gap.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(Gap.lg),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.volt.withValues(alpha: 0.1),
              ),
              child: Icon(icon, size: 30, color: AppColors.voltInk),
            ),
            Gap.h16,
            Text(title,
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center),
            Gap.h8,
            Text(message,
                style: Theme.of(context).textTheme.bodyMedium,
                textAlign: TextAlign.center),
            if (action != null) ...[Gap.h24, action!],
          ],
        ),
      ),
    );
  }
}
