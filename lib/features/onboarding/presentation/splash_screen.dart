import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/brand/forge_logo.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../profile/providers/profile_provider.dart';

/// Brand moment, then straight into the app. Decides between onboarding and
/// the shell based on whether a profile exists.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 1400));
      if (!mounted) return;
      final onboarded = ref.read(profileProvider.notifier).isOnboarded;
      context.go(onboarded ? Routes.home : Routes.onboarding);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -0.25),
            radius: 1.1,
            colors: [
              AppColors.isDark ? const Color(0xFF16200A) : const Color(0xFFE8F3CE),
              AppColors.void0,
            ],
          ),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ForgeLogo(size: 112)
                  .animate()
                  .scale(duration: 600.ms, curve: Curves.easeOutBack)
                  .fadeIn(duration: 400.ms),
              Gap.h24,
              ForgeWordmark(size: 34, showMark: false)
                  .animate(delay: 250.ms)
                  .fadeIn(duration: 500.ms)
                  .slideY(begin: 0.3, end: 0),
              Gap.h8,
              Text(
                Brand.longTagline,
                style: AppType.body(13, w: FontWeight.w600, c: AppColors.textMid, ls: 1.4),
              ).animate(delay: 450.ms).fadeIn(duration: 500.ms),
            ],
          ),
        ),
      ),
    );
  }
}
