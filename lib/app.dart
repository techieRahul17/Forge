import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/brand/forge_logo.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'features/profile/providers/profile_provider.dart';

class ForgeApp extends ConsumerWidget {
  const ForgeApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: Brand.name,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ref.watch(themeModeProvider),
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) {
        // Hand the resolved brightness to the palette before anything below
        // paints. `builder` runs during MaterialApp's own build, so every
        // descendant — including the CustomPainters that have no context at
        // paint time — reads the correct surfaces this frame.
        AppColors.brightness = Theme.of(context).brightness;
        return MediaQuery.withNoTextScaling(child: child!);
      },
    );
  }
}
