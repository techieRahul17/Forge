import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/brand/forge_logo.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../auth/providers/auth_provider.dart';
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
    WidgetsBinding.instance.addPostFrameCallback((_) => _boot());
  }

  /// Decides where to go, and **always** goes somewhere.
  ///
  /// The splash is the one screen with no way out, so nothing it awaits may be
  /// able to hang it: the session refresh is capped by a timeout and wrapped in
  /// a catch, and the navigation happens outside both. An unreachable auth
  /// backend should cost you three seconds, not the whole app.
  Future<void> _boot() async {
    try {
      // Refresh the Google session while the brand moment plays, so the two
      // waits overlap instead of stacking.
      await Future.wait<void>([
        ref
            .read(authProvider.notifier)
            .restore()
            .timeout(const Duration(seconds: 3))
            .catchError((Object e) => debugPrint('Session restore skipped: $e')),
        Future<void>.delayed(const Duration(milliseconds: 1400)),
      ]);
    } catch (e) {
      debugPrint('Splash boot recovered from: $e');
    }

    if (!mounted) return;

    if (ref.read(authProvider) == null) {
      context.go(Routes.signIn);
      return;
    }
    final onboarded = ref.read(profileProvider.notifier).isOnboarded;
    context.go(onboarded ? Routes.home : Routes.onboarding);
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
              ForgeWordmark(
                size: 34,
                showMark: false,
              ).animate(delay: 250.ms).fadeIn(duration: 500.ms).slideY(begin: 0.3, end: 0),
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
