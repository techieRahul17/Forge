import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// The app's base surface. Every panel in FORGE is one of these so corner
/// radii, borders and press feedback stay identical everywhere.
///
/// Tappable cards paint their fill as an [Ink] decoration rather than a
/// `Container` inside the `InkWell` — a container child covers the splash, so
/// the card reacts to taps invisibly and reads as dead. See [GdButton] for the
/// same fix on buttons.
class GdCard extends StatefulWidget {
  const GdCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(Gap.lg),
    this.onTap,
    this.onLongPress,
    this.accent,
    this.gradient,
    this.borderRadius = Radii.rLg,
    this.glass = false,
    this.elevated = false,
  });

  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// Draws a hairline glow in this colour — used to tint a card by feature.
  final Color? accent;

  final Gradient? gradient;
  final BorderRadius borderRadius;

  /// Frosted translucent variant, for cards laid over the ambient wash.
  final bool glass;

  final bool elevated;

  @override
  State<GdCard> createState() => _GdCardState();
}

class _GdCardState extends State<GdCard> {
  bool _down = false;

  /// Pointer hover (web / desktop / trackpad). Lifts tappable cards slightly
  /// so a mouse user can see what is interactive before clicking.
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final base = widget.elevated ? AppColors.surfaceHi : scheme.surface;

    final decoration = BoxDecoration(
      color: widget.gradient == null
          ? (widget.glass ? base.withValues(alpha: dark ? 0.55 : 0.72) : base)
          : null,
      gradient: widget.gradient,
      borderRadius: widget.borderRadius,
      border: Border.all(
        color:
            widget.accent?.withValues(alpha: _hover ? 0.6 : 0.35) ??
            (_hover ? AppColors.textLow.withValues(alpha: 0.6) : scheme.outline),
      ),
    );

    final shadow = <BoxShadow>[
      if (widget.accent != null)
        BoxShadow(
          color: widget.accent!.withValues(alpha: dark ? 0.16 : 0.13),
          blurRadius: 28,
          spreadRadius: -6,
          offset: const Offset(0, 8),
        )
      else if (widget.elevated)
        BoxShadow(
          color: Colors.black.withValues(alpha: dark ? 0.4 : 0.07),
          blurRadius: 24,
          offset: const Offset(0, 10),
        ),
    ];

    // ---- Static card: no ink machinery needed. ----
    if (widget.onTap == null && widget.onLongPress == null) {
      Widget content = Container(
        padding: widget.padding,
        decoration: decoration.copyWith(boxShadow: shadow),
        child: widget.child,
      );
      if (widget.glass) content = _frost(content);
      return content;
    }

    // ---- Tappable card ----
    final tint = widget.accent ?? AppColors.volt;

    Widget surface = Material(
      color: Colors.transparent,
      borderRadius: widget.borderRadius,
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: decoration,
        child: InkWell(
          borderRadius: widget.borderRadius,
          splashColor: tint.withValues(alpha: 0.10),
          highlightColor: tint.withValues(alpha: 0.05),
          onTapDown: (_) => setState(() => _down = true),
          onTapCancel: () => setState(() => _down = false),
          onLongPress: widget.onLongPress == null
              ? null
              : () {
                  HapticFeedback.mediumImpact();
                  widget.onLongPress!();
                },
          onTap: widget.onTap == null
              ? null
              : () {
                  setState(() => _down = false);
                  HapticFeedback.selectionClick();
                  widget.onTap!();
                },
          child: Padding(padding: widget.padding, child: widget.child),
        ),
      ),
    );

    if (widget.glass) surface = _frost(surface);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedSlide(
        offset: Offset(0, _hover && !_down ? -0.006 : 0),
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        child: AnimatedScale(
          scale: _down ? 0.985 : 1,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: DecoratedBox(
            decoration: BoxDecoration(borderRadius: widget.borderRadius, boxShadow: shadow),
            child: surface,
          ),
        ),
      ),
    );
  }

  Widget _frost(Widget child) => ClipRRect(
    borderRadius: widget.borderRadius,
    child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18), child: child),
  );
}

/// Full-bleed hero panel with a gradient wash — the top of each tab.
class GdHero extends StatelessWidget {
  const GdHero({
    super.key,
    required this.child,
    required this.seed,
    this.height,
    this.padding = const EdgeInsets.fromLTRB(Gap.xl, Gap.xl, Gap.xl, Gap.xl),
  });

  final Widget child;
  final Color seed;
  final double? height;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(gradient: AppColors.ambient(seed)),
      child: child,
    );
  }
}
