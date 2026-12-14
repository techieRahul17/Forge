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

  Future<void> _next() async {
    if (!mounted) return;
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
    final googleReady = ref.watch(googleAvailableProvider);

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -0.5),
            radius: 1.2,
            colors: [
              AppColors.isDark ? const Color(0xFF16200A) : const Color(0xFFE8F3CE),
              AppColors.void0,
            ],
          ),
        ),
        child: SafeArea(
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
                    accent: AppColors.rose,
                    padding: const EdgeInsets.all(Gap.md),
                    child: Row(
                      children: [
                        Icon(Icons.error_outline_rounded, size: 18, color: AppColors.roseInk),
                        Gap.w12,
                        Expanded(
                          child: Text(_error!, style: Theme.of(context).textTheme.bodySmall),
                        ),
                      ],
                    ),
                  ),
                  Gap.h16,
                ],

                if (googleReady)
                  _GoogleButton(busy: _busy, onPressed: _busy ? null : _google)
                else
                  GdCard(
                    padding: const EdgeInsets.all(Gap.md),
                    child: Row(
                      children: [
                        Icon(Icons.info_outline_rounded, size: 18, color: AppColors.textMid),
                        Gap.w12,
                        Expanded(
                          child: Text(
                            'Google Sign-In is not configured for this build. '
                            'See README → Google Sign-In setup.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),

                Gap.h12,
                GdButton(
                  label: googleReady ? 'Continue without an account' : 'Get started',
                  icon: googleReady ? null : Icons.arrow_forward_rounded,
                  style: googleReady ? GdButtonStyle.ghost : GdButtonStyle.primary,
                  expanded: true,
                  loading: _busy && !googleReady,
                  onPressed: _busy ? null : _guest,
                ),

                Gap.h24,
                Text(
                  'Your training data lives on this device either way. '
                  'Signing in just names the account.',
                  textAlign: TextAlign.center,
                  style: AppType.body(11.5, h: 1.5, c: AppColors.textLow),
                ),
                Gap.h24,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Google's button, per their branding guidance: white surface, full-colour
/// mark, dark label. Drawn rather than shipped as an asset.
class _GoogleButton extends StatelessWidget {
  const _GoogleButton({required this.busy, this.onPressed});

  final bool busy;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Material(
        color: Colors.white,
        borderRadius: Radii.rMd,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          splashColor: Colors.black.withValues(alpha: 0.08),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: Gap.lg - 2),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (busy)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF4285F4)),
                  )
                else
                  const SizedBox(width: 18, height: 18, child: CustomPaint(painter: _GoogleMark())),
                Gap.w12,
                Text(
                  'Continue with Google',
                  style: AppType.body(14.5, w: FontWeight.w700, c: const Color(0xFF1F1F1F)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The four-colour "G", drawn as arcs.
class _GoogleMark extends CustomPainter {
  const _GoogleMark();

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final rect = Rect.fromCircle(center: Offset(r, r), radius: r * 0.78);
    final stroke = r * 0.44;

    void arc(double startDeg, double sweepDeg, Color color) {
      canvas.drawArc(
        rect,
        startDeg * 3.1415926535 / 180,
        sweepDeg * 3.1415926535 / 180,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..color = color,
      );
    }

    arc(-18, -70, const Color(0xFFEA4335)); // red, top right→top
    arc(-88, -75, const Color(0xFFFBBC05)); // yellow, left
    arc(-163, -105, const Color(0xFF34A853)); // green, bottom
    arc(92, -110, const Color(0xFF4285F4)); // blue, right

    // The bar of the G.
    canvas.drawRect(
      Rect.fromLTWH(r, r - stroke * 0.42, r * 0.86, stroke * 0.84),
      Paint()..color = const Color(0xFF4285F4),
    );
  }

  @override
  bool shouldRepaint(covariant _GoogleMark oldDelegate) => false;
}
