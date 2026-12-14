import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/date_x.dart';

enum GdButtonStyle {
  /// Solid accent. One per view.
  primary,

  /// Grey.
  secondary,

  /// Grey with an accent label.
  tonal,

  /// Text only.
  ghost,

  /// Destructive.
  danger,

  /// Black, for use on a solid lime or pink block.
  onAccent,
}

/// The app's action button.
///
/// Three things make it feel physical rather than painted-on:
///
///  * The fill is an [Ink] decoration, **not** a `Container` inside the
///    `InkWell`. A container child paints its own opaque background over the
///    splash, which silently swallows every ripple — the button works but looks
///    inert. `Ink` paints into the enclosing `Material` so the splash lands on
///    top where you can see it.
///  * Press scales the button to 96%, so touch has weight.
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
    final tint = widget.accent ?? AppColors.lime;
    const radius = BorderRadius.all(Radius.circular(99));
    final hi = AppColors.surfaceHi;

    // Disabled is a muted, fully-opaque treatment — never a faded copy.
    final (Color bg, Color fg) = switch ((_enabled, widget.style)) {
      (false, GdButtonStyle.ghost) => (Colors.transparent, AppColors.textLow),
      (false, _) => (hi, AppColors.textLow),
      (true, GdButtonStyle.primary) => (tint, AppColors.on(tint)),
      (true, GdButtonStyle.secondary) => (hi, AppColors.textHi),
      (true, GdButtonStyle.tonal) => (hi, AppColors.ink(tint)),
      (true, GdButtonStyle.ghost) => (Colors.transparent, AppColors.ink(tint)),
      (true, GdButtonStyle.danger) => (hi, AppColors.pinkInk),
      (true, GdButtonStyle.onAccent) => (Colors.black, Colors.white),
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
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              widget.label,
              maxLines: 1,
              style: AppType.body(widget.compact ? 13 : 14.5, w: FontWeight.w700, c: fg),
            ),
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
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(color: bg, borderRadius: radius),
          child: InkWell(
            borderRadius: radius,
            // Splash tinted off the foreground so it shows on every variant.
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

  /// Fills the whole disc with [accent] instead of just the glyph.
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final enabled = onPressed != null;
    final tint = accent ?? scheme.onSurface;
    final fg = enabled ? (filled ? AppColors.on(tint) : AppColors.ink(tint)) : AppColors.textLow;

    final button = Material(
      color: filled && enabled ? tint : AppColors.surfaceHi,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        splashColor: fg.withValues(alpha: 0.18),
        highlightColor: fg.withValues(alpha: 0.08),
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
    final tint = accent ?? AppColors.lime;
    final fg = selected ? AppColors.on(tint) : AppColors.textMid;

    return Material(
      color: selected ? tint : AppColors.surfaceHi,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        splashColor: fg.withValues(alpha: 0.16),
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
              if (icon != null) ...[Icon(icon, size: compact ? 13 : 15, color: fg), Gap.w4],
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

/// Small read-only tag: a rank, a status, a category.
class GdBadge extends StatelessWidget {
  const GdBadge(this.label, {super.key, this.color, this.icon, this.solid = false});

  final String label;

  /// Text and icon colour, or the fill when [solid].
  final Color? color;
  final IconData? icon;
  final bool solid;

  @override
  Widget build(BuildContext context) {
    final fg = solid
        ? AppColors.on(color ?? AppColors.lime)
        : color == null
        ? AppColors.textMid
        : AppColors.ink(color!);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: solid ? (color ?? AppColors.lime) : AppColors.surfaceHi,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 13, color: fg), Gap.w4],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.body(11.5, w: FontWeight.w700, c: fg),
            ),
          ),
        ],
      ),
    );
  }
}

/// Monday to Sunday as tappable cells. Used wherever days are picked or shown.
class GdWeekdays extends StatelessWidget {
  const GdWeekdays({super.key, required this.days, this.onTap, this.height = 40, this.accent});

  final List<int> days;
  final ValueChanged<int>? onTap;
  final double height;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final tint = accent ?? AppColors.lime;
    return Row(
      children: [
        for (var d = DateTime.monday; d <= DateTime.sunday; d++) ...[
          Expanded(
            child: Semantics(
              button: onTap != null,
              selected: days.contains(d),
              label: Dates.weekdayLabel(d),
              excludeSemantics: true,
              child: Material(
                color: days.contains(d) ? tint : AppColors.surfaceHi,
                borderRadius: Radii.rSm,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onTap == null
                      ? null
                      : () {
                          HapticFeedback.selectionClick();
                          onTap!(d);
                        },
                  child: SizedBox(
                    height: height,
                    child: Center(
                      child: Text(
                        Dates.weekdayShort(d),
                        style: AppType.body(
                          height < 36 ? 12 : 13.5,
                          w: FontWeight.w700,
                          c: days.contains(d) ? AppColors.on(tint) : AppColors.textLow,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (d != DateTime.sunday) Gap.w4,
        ],
      ],
    );
  }
}
