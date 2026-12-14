import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// The app's base surface: a flat panel on the page. Depth comes from the step
/// in grey, never from a shadow, outline or gradient.
///
/// [fill] turns the card into a solid accent block. Use it once per screen,
/// for the one thing the user is most likely to want. Put
/// [AppColors.onAccent] text on it.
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
    this.fill,
    this.selected = false,
    this.borderRadius = Radii.rLg,
    this.elevated = false,
  });

  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// Solid accent background.
  final Color? fill;

  /// Draws the selection outline, for cards used as a choice or marking "you".
  final bool selected;

  final BorderRadius borderRadius;

  /// One step lighter, for a card that sits on another card or a sheet.
  final bool elevated;

  @override
  State<GdCard> createState() => _GdCardState();
}

class _GdCardState extends State<GdCard> {
  bool _down = false;

  /// Pointer hover (web / desktop / trackpad), so a mouse user can see what is
  /// interactive before clicking.
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final base = widget.fill ?? (widget.elevated ? AppColors.surfaceHi : AppColors.surface);
    final over = widget.fill == null ? AppColors.textHi : AppColors.onAccent;

    final decoration = BoxDecoration(
      color: _hover ? Color.alphaBlend(over.withValues(alpha: 0.05), base) : base,
      borderRadius: widget.borderRadius,
      // White cards on a light page need an edge; black does not.
      border: widget.selected
          ? Border.all(color: AppColors.limeInk, width: 2)
          : AppColors.isDark || widget.fill != null
          ? null
          : Border.all(color: AppColors.stroke),
    );

    // ---- Static card: no ink machinery needed. ----
    if (widget.onTap == null && widget.onLongPress == null) {
      return Container(padding: widget.padding, decoration: decoration, child: widget.child);
    }

    // ---- Tappable card ----
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedScale(
        scale: _down ? 0.985 : 1,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: Material(
          color: Colors.transparent,
          borderRadius: widget.borderRadius,
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: decoration,
            child: InkWell(
              borderRadius: widget.borderRadius,
              splashColor: over.withValues(alpha: 0.10),
              highlightColor: over.withValues(alpha: 0.05),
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
        ),
      ),
    );
  }
}
