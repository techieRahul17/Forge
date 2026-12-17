import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/brand/forge_logo.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../core/widgets/gd_card.dart';
import '../../../data/models/account.dart';
import '../../profile/providers/profile_provider.dart';
import '../providers/auth_provider.dart';
import 'google_widgets.dart';

/// The front door.
///
/// Google sign-in is offered when the build is configured for it, and a local
/// account is *always* offered. FORGE stores everything on-device, so an
/// account buys you a name and a photo, not access — gating the app behind
/// OAuth would be gating it behind the developer's Google Cloud project.
class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  bool _busy = false;
  String? _error;
  bool _left = false;

  Future<void> _next() async {
    if (!mounted || _left) return;
    _left = true;
    // A returning user with a profile skips straight past onboarding.
    final onboarded = ref.read(profileProvider.notifier).isOnboarded;
    context.go(onboarded ? Routes.home : Routes.onboarding);
  }

  Future<void> _google() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authProvider.notifier).signInWithGoogle();
      await _next();
    } on AuthException catch (e) {
      // Cancelling is a normal thing to do, not an error worth shouting about.
      if (!mounted) return;
      setState(() => _error = e.failure == AuthFailure.cancelled ? null : e.failure.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _guest() async {
    setState(() => _busy = true);
    await ref.read(authProvider.notifier).continueAsGuest();
    await _next();
  }

  @override
  Widget build(BuildContext context) {
    final showGoogle = GoogleSignInButton.shows(ref);
    // On web, Google's own button signs in without telling this screen.
    ref.listen(authProvider, (before, now) {
      if (now != null && !now.isGuest && (before?.isGuest ?? true)) _next();
    });

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.xl),
          child: Column(
            children: [
              const Spacer(flex: 3),

              const ForgeLogo(
                size: 112,
              ).animate().scale(duration: 550.ms, curve: Curves.easeOutBack).fadeIn(),
              Gap.h24,
              const ForgeWordmark(
                size: 36,
                showMark: false,
              ).animate(delay: 180.ms).fadeIn(duration: 450.ms).slideY(begin: 0.25, end: 0),
              Gap.h12,
              Text(
                'You are the iron.\nTraining is the hammer.',
                textAlign: TextAlign.center,
                style: AppType.body(15, h: 1.5, w: FontWeight.w600, c: AppColors.textMid),
              ).animate(delay: 340.ms).fadeIn(duration: 450.ms),

              const Spacer(flex: 4),

              if (_error != null) ...[
                GdCard(
                  padding: const EdgeInsets.all(Gap.md),
                  child: Row(
                    children: [
                      Icon(Icons.error_outline_rounded, size: 18, color: AppColors.pinkInk),
                      Gap.w12,
                      Expanded(child: Text(_error!, style: Theme.of(context).textTheme.bodySmall)),
                    ],
                  ),
                ),
                Gap.h16,
              ],

              if (showGoogle) ...[
                GoogleSignInButton(busy: _busy, onPressed: _busy ? null : _google),
                Gap.h12,
              ],
              GdButton(
                label: showGoogle ? 'Continue without an account' : 'Get started',
                icon: showGoogle ? null : Icons.arrow_forward_rounded,
                style: showGoogle ? GdButtonStyle.ghost : GdButtonStyle.primary,
                expanded: true,
                loading: _busy && !showGoogle,
                onPressed: _busy ? null : _guest,
              ),

              Gap.h24,
              Text(
                showGoogle
                    ? 'Your training data stays on this device either way. '
                          'Google gives the account your name and photo.'
                    : 'No account needed. Your training data stays on this device.',
                textAlign: TextAlign.center,
                style: AppType.body(11.5, h: 1.5, c: AppColors.textLow),
              ),
              Gap.h24,
            ],
          ),
        ),
      ),
    );
  }
}
