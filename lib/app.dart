import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/brand/forge_logo.dart';
import 'core/feedback/fx.dart';
import 'core/layout/responsive.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'features/profile/providers/profile_provider.dart';

class ForgeApp extends ConsumerWidget {
  const ForgeApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Loads the Vibration and Sounds switches before anything is tapped.
    ref.watch(fxSettingsProvider);
    return MaterialApp.router(
      title: Brand.name,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ref.watch(themeModeProvider),
      routerConfig: ref.watch(routerProvider),
      scrollBehavior: const ForgeScrollBehavior(),
      builder: (context, child) {
        // Hand the resolved brightness to the palette before anything below
        // paints. `builder` runs during MaterialApp's own build, so every
        // descendant — including the CustomPainters that have no context at
        // paint time — reads the correct surfaces this frame.
        AppColors.brightness = Theme.of(context).brightness;
        // Respect the user's accessibility text size, within a band the
        // layouts are designed for. Locking it to 1.0 shut out low-vision
        // users; letting it run unbounded breaks the dense metric tiles.
        return MediaQuery.withClampedTextScaling(
          minScaleFactor: 0.9,
          maxScaleFactor: 1.2,
          child: _RepaintOnThemeChange(brightness: Theme.of(context).brightness, child: child!),
        );
      },
    );
  }
}

/// Rebuilds every widget on screen when light and dark swap.
///
/// The palette is read through static getters, which Flutter can't track, so a
/// widget that never asks for `Theme.of` would keep its old colours until you
/// left the page. Marking the tree dirty keeps all state, unlike a new key.
class _RepaintOnThemeChange extends StatefulWidget {
  const _RepaintOnThemeChange({required this.brightness, required this.child});

  final Brightness brightness;
  final Widget child;

  @override
  State<_RepaintOnThemeChange> createState() => _RepaintOnThemeChangeState();
}

class _RepaintOnThemeChangeState extends State<_RepaintOnThemeChange> {
  @override
  void didUpdateWidget(_RepaintOnThemeChange old) {
    super.didUpdateWidget(old);
    if (old.brightness == widget.brightness) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      void visit(Element e) {
        e.markNeedsBuild();
        e.visitChildren(visit);
      }

      (context as Element).visitChildren(visit);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
