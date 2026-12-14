import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Material 3 window size classes. Every layout decision in FORGE keys off
/// one of these instead of a raw pixel width, so phones, foldables, tablets,
/// desktop windows and the web build all land on a deliberate layout.
enum WindowClass {
  /// Phones in portrait: < 600 dp.
  compact,

  /// Large phones in landscape, foldables, small tablets: 600–1023 dp.
  medium,

  /// Tablets in landscape, desktop and web: >= 1024 dp.
  expanded;

  static WindowClass of(double width) => width >= Breakpoints.expanded
      ? WindowClass.expanded
      : width >= Breakpoints.medium
      ? WindowClass.medium
      : WindowClass.compact;

  bool get isCompact => this == WindowClass.compact;
  bool get isMedium => this == WindowClass.medium;
  bool get isExpanded => this == WindowClass.expanded;

  /// True when there is room for side navigation instead of a bottom bar.
  bool get hasSideNav => !isCompact;
}

abstract final class Breakpoints {
  static const medium = 600.0;
  static const expanded = 1024.0;

  /// Readable column width for content screens. Wider than a phone so grids
  /// can breathe on tablets, narrow enough that lines of text stay scannable.
  static const content = 760.0;

  /// Width for focused, single-task flows (chat, editors, onboarding).
  static const focused = 640.0;
}

extension ResponsiveContext on BuildContext {
  /// Window class of the space this widget has. Inside a [ResponsiveFrame]
  /// that is the column, not the whole window — so a screen asks "how much
  /// room do *I* have", which is the question layouts actually care about.
  /// Reads [MediaQuery.sizeOf], so callers rebuild when the window resizes.
  WindowClass get windowClass => WindowClass.of(MediaQuery.sizeOf(this).width);

  /// Horizontal page gutter that grows with the available width.
  double get gutter {
    final w = MediaQuery.sizeOf(this).width;
    if (w >= Breakpoints.content) return 24;
    if (w >= 420) return 20;
    return 16;
  }

  /// Picks a value by window class: `context.pick(2, medium: 3, expanded: 4)`.
  T pick<T>(T compact, {T? medium, T? expanded}) {
    switch (windowClass) {
      case WindowClass.compact:
        return compact;
      case WindowClass.medium:
        return medium ?? compact;
      case WindowClass.expanded:
        return expanded ?? medium ?? compact;
    }
  }
}

/// Centers a screen in a readable column on wide windows.
///
/// The important trick is the [MediaQuery] override: descendants that size
/// themselves from `MediaQuery.sizeOf(context).width` (chat bubbles at 72% of
/// the screen, story tap zones, sheets) see the *column* width, not the whole
/// monitor. So every existing screen becomes tablet- and desktop-safe without
/// being rewritten, and phones are untouched because the frame is a no-op
/// whenever the window is already narrower than [maxWidth].
class ResponsiveFrame extends StatelessWidget {
  const ResponsiveFrame({
    super.key,
    required this.child,
    this.maxWidth = Breakpoints.content,
    this.background,
  });

  final Widget child;
  final double maxWidth;

  /// Paint for the gutters either side of the column. Defaults to the page
  /// background with a faint ambient wash so the edges don't look empty.
  final Color? background;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (!constraints.hasBoundedWidth || constraints.maxWidth <= maxWidth + 1) {
          return child;
        }
        final mq = MediaQuery.of(context);
        final width = math.min(maxWidth, constraints.maxWidth);
        final gutter = (constraints.maxWidth - width) / 2;

        return DecoratedBox(
          decoration: BoxDecoration(
            color: background ?? AppColors.void0,
            gradient: background == null
                ? RadialGradient(
                    center: const Alignment(0, -1.2),
                    radius: 1.4,
                    // Opaque stops: a gradient replaces `color`, so a
                    // translucent stop would let the bare canvas show through.
                    colors: [
                      Color.alphaBlend(
                        AppColors.volt.withValues(alpha: AppColors.isDark ? 0.06 : 0.08),
                        AppColors.void0,
                      ),
                      AppColors.void0,
                    ],
                  )
                : null,
          ),
          child: Center(
            child: SizedBox(
              width: width,
              child: MediaQuery(
                data: mq.copyWith(
                  size: Size(width, mq.size.height),
                  // Side gutters already keep content off any display cutout.
                  padding: mq.padding.copyWith(
                    left: math.max(0, mq.padding.left - gutter),
                    right: math.max(0, mq.padding.right - gutter),
                  ),
                  viewPadding: mq.viewPadding.copyWith(
                    left: math.max(0, mq.viewPadding.left - gutter),
                    right: math.max(0, mq.viewPadding.right - gutter),
                  ),
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.symmetric(vertical: BorderSide(color: AppColors.strokeSoft)),
                  ),
                  child: child,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Smooth, platform-appropriate scrolling everywhere: bouncing physics on
/// touch, and click-drag scrolling for mouse and trackpad on web/desktop so
/// horizontal rails (stories, chips) are usable without a touchscreen.
class ForgeScrollBehavior extends MaterialScrollBehavior {
  const ForgeScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
    PointerDeviceKind.invertedStylus,
  };

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const BouncingScrollPhysics(parent: RangeMaintainingScrollPhysics());
}

/// Equal-width tiles that reflow by available width: e.g. 2 columns on a
/// phone, 4 on a tablet. Tiles in a row share the row's height, so stat cards
/// with different label lengths still line up.
class ResponsiveGrid extends StatelessWidget {
  const ResponsiveGrid({
    super.key,
    required this.children,
    this.minTileWidth = 160,
    this.maxColumns = 4,
    this.spacing = 12,
  });

  final List<Widget> children;

  /// A column is only added once every tile can be at least this wide.
  final double minTileWidth;
  final int maxColumns;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final fit = ((c.maxWidth + spacing) / (minTileWidth + spacing)).floor();
        final cols = fit.clamp(1, maxColumns);
        final rows = <Widget>[];
        for (var i = 0; i < children.length; i += cols) {
          final cells = <Widget>[];
          for (var j = 0; j < cols; j++) {
            if (j > 0) cells.add(SizedBox(width: spacing));
            final k = i + j;
            cells.add(Expanded(child: k < children.length ? children[k] : const SizedBox()));
          }
          if (rows.isNotEmpty) rows.add(SizedBox(height: spacing));
          rows.add(
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: cells),
            ),
          );
        }
        return Column(mainAxisSize: MainAxisSize.min, children: rows);
      },
    );
  }
}
