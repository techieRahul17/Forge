import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

enum GdButtonStyle { primary, secondary, tonal, ghost, danger }

/// The app's action button.
///
/// Three things make it feel physical rather than painted-on:
///
///  * The fill is an [Ink] decoration, **not** a `Container` inside the
///    `InkWell`. A container child paints its own opaque background over the
///    splash, which silently swallows every ripple — the button works but looks
///    inert. `Ink` paints into the enclosing `Material` so the splash lands on
///    top where you can see it.
///  * Press scales the button to 96% and drops its glow, so touch has weight.
///  * Disabled is drawn as a *distinct muted style* at full opacity rather than
///    a translucent copy of the enabled one. A blanket opacity makes enabled
///    buttons look half-off too; a solid grey reads unambiguously as "off".
class GdButton extends StatefulWidget {
  const GdButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.trailingIcon,
    this.style = GdButtonStyle.primary,
    this.expanded = false,
    this.loading = false,
    this.accent,
    this.compact = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final IconData? trailingIcon;
  final GdButtonStyle style;
  final bool expanded;
  final bool loading;
  final Color? accent;
  final bool compact;

  @override
  State<GdButton> createState() => _GdButtonState();
}

class _GdButtonState extends State<GdButton> {
  bool _down = false;

  bool get _enabled => widget.onPressed != null && !widget.loading;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tint = widget.accent ?? AppColors.volt;
    final radius = widget.compact ? Radii.rSm : Radii.rMd;

    // Muted, fully-opaque disabled treatment — never a faded copy.
    final offBg = AppColors.surfaceHi;
    final offFg = AppColors.textLow;

    final (Gradient? gradient, Color bg, Color fg, Color? border) = switch (
        (_enabled, widget.style)) {
      (false, GdButtonStyle.ghost) => (null, Colors.transparent, offFg, null),
      (false, _) => (null, offBg, offFg, AppColors.stroke),
      (true, GdButtonStyle.primary) => (
          LinearGradient(
            colors: [
              Color.lerp(tint, Colors.white, AppColors.isDark ? 0.10 : 0.0)!,
              Color.lerp(tint, Colors.black, 0.22)!,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          Colors.transparent,
          AppColors.on(tint),
          null,
        ),
      (true, GdButtonStyle.secondary) => (
          null,
          scheme.surface,
          scheme.onSurface,
          scheme.outline,
        ),
      (true, GdButtonStyle.tonal) => (
          null,
          tint.withValues(alpha: AppColors.isDark ? 0.16 : 0.13),
          AppColors.ink(tint),
          tint.withValues(alpha: 0.34),
        ),
      (true, GdButtonStyle.ghost) => (null, Colors.transparent, AppColors.ink(tint), null),
      (true, GdButtonStyle.danger) => (
          null,
          AppColors.rose.withValues(alpha: AppColors.isDark ? 0.14 : 0.11),
          AppColors.roseInk,
          AppColors.rose.withValues(alpha: 0.42),
        ),
    };

    final content = Row(
      mainAxisSize: widget.expanded ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.loading)
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2, color: fg),
          )
        else if (widget.icon != null)
          Icon(widget.icon, size: widget.compact ? 16 : 18, color: fg),
        if (widget.loading || widget.icon != null) Gap.w8,
        Flexible(
          child: Text(
            widget.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.body(widget.compact ? 13 : 14.5, w: FontWeight.w700, c: fg),
          ),
        ),
        if (widget.trailingIcon != null) ...[
          Gap.w8,
          Icon(widget.trailingIcon, size: widget.compact ? 15 : 17, color: fg),
        ],
      ],
    );

    final button = AnimatedScale(
      scale: _down ? 0.96 : 1,
      duration: const Duration(milliseconds: 110),
      curve: Curves.easeOut,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: [
            if (widget.style == GdButtonStyle.primary && _enabled && !_down)
              BoxShadow(
                color: tint.withValues(alpha: AppColors.isDark ? 0.34 : 0.28),
                blurRadius: 20,
                offset: const Offset(0, 6),
              ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: BoxDecoration(
              color: gradient == null ? bg : null,
              gradient: gradient,
              borderRadius: radius,
              border: border == null ? null : Border.all(color: border),
            ),
            child: InkWell(
              borderRadius: radius,
              // Splash tinted off the foreground so it shows on every variant,
              // including the gradient primary where a white ripple vanishes.
              splashColor: fg.withValues(alpha: 0.16),
              highlightColor: fg.withValues(alpha: 0.07),
              onTapDown: _enabled ? (_) => setState(() => _down = true) : null,
              onTapCancel: _enabled ? () => setState(() => _down = false) : null,
              onTap: _enabled
                  ? () {
                      setState(() => _down = false);
                      HapticFeedback.lightImpact();
                      widget.onPressed!();
                    }
                  : null,
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: widget.compact ? Gap.md : Gap.xl,
                  vertical: widget.compact ? Gap.sm + 2 : Gap.lg - 2,
                ),
                child: content,
              ),
            ),
          ),
        ),
      ),
    );

    return widget.expanded ? SizedBox(width: double.infinity, child: button) : button;
  }
}

/// Circular icon button used in app bars and card corners.
class GdIconButton extends StatelessWidget {
  const GdIconButton({
    super.key,
    required this.icon,
    this.onPressed,
    this.tooltip,
    this.accent,
    this.size = 40,
    this.filled = false,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final Color? accent;
  final double size;

  /// Tints the whole disc in [accent] instead of just the glyph.
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final enabled = onPressed != null;
    final tint = accent ?? scheme.onSurface;
    final fg = enabled ? (filled ? AppColors.ink(tint) : tint) : AppColors.textLow;

    final button = Material(
      color: filled && enabled
          ? tint.withValues(alpha: AppColors.isDark ? 0.16 : 0.13)
          : scheme.surface,
      shape: CircleBorder(
        side: BorderSide(
          color: filled && enabled ? tint.withValues(alpha: 0.34) : scheme.outline,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        splashColor: tint.withValues(alpha: 0.18),
        highlightColor: tint.withValues(alpha: 0.08),
        onTap: enabled
            ? () {
                HapticFeedback.selectionClick();
                onPressed!();
              }
            : null,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, size: size * 0.45, color: fg),
        ),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}

/// Selectable pill — the app's single choice-chip.
///
/// Six screens had grown their own near-identical copy of this built on a bare
/// `GestureDetector`, which meant no ripple and no haptic on any of them.
class GdPill extends StatelessWidget {
  const GdPill({
    super.key,
    required this.label,
    required this.selected,
    this.onTap,
    this.accent,
    this.icon,
    this.compact = false,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final Color? accent;
  final IconData? icon;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final tint = accent ?? AppColors.volt;
    final fg = selected ? AppColors.ink(tint) : AppColors.textMid;
    const shape = StadiumBorder();

    return Material(
      color: selected
          ? tint.withValues(alpha: AppColors.isDark ? 0.16 : 0.13)
          : Theme.of(context).colorScheme.surface,
      shape: shape.copyWith(
        side: BorderSide(color: selected ? tint : Theme.of(context).colorScheme.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        splashColor: tint.withValues(alpha: 0.16),
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap!();
              },
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? Gap.md - 2 : Gap.md,
            vertical: compact ? Gap.xs + 2 : Gap.sm,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: compact ? 13 : 15, color: fg),
                Gap.w4,
              ],
              Text(
                label,
                style: AppType.body(compact ? 12 : 12.5, w: FontWeight.w600, c: fg),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
