import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/gd_button.dart';
import '../../../services/auth/auth_service.dart';
import '../providers/auth_provider.dart';
import 'google_web_button_stub.dart' if (dart.library.js_interop) 'google_web_button_web.dart';

/// The one Google button in the app, on the sign-in screen and in Profile.
///
/// * Configured on Android or iOS: our button, which calls [onPressed].
/// * Configured on web: Google's own button. The result arrives on
///   [AuthService.signIns], which the screen listens to.
/// * Not configured, in a debug build: our button, which explains the setup
///   instead of failing. Release builds show nothing, because there is nothing
///   the person holding the phone can do about it.
class GoogleSignInButton extends ConsumerWidget {
  const GoogleSignInButton({super.key, required this.onPressed, this.busy = false});

  final VoidCallback? onPressed;
  final bool busy;

  /// Whether this widget draws anything in this build.
  static bool shows(WidgetRef ref) => ref.watch(googleAvailableProvider) || kDebugMode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ready = ref.watch(googleAvailableProvider);
    final auth = ref.watch(authServiceProvider);
    if (!ready && !kDebugMode) return const SizedBox.shrink();
    if (ready && auth.usesGoogleButton) {
      return LayoutBuilder(builder: (context, box) => Center(child: googleWebButton(box.maxWidth)));
    }
    return _GoogleButton(
      busy: busy,
      onPressed: ready ? onPressed : () => showGoogleSetupSheet(context),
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
    return Semantics(
      button: true,
      label: 'Continue with Google',
      child: SizedBox(
        width: double.infinity,
        child: Material(
          color: Colors.white,
          borderRadius: Radii.rMd,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: busy ? null : onPressed,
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
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CustomPaint(painter: GoogleMark()),
                    ),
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
      ),
    );
  }
}

/// The four-colour "G", drawn as arcs.
class GoogleMark extends CustomPainter {
  const GoogleMark();

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final rect = Rect.fromCircle(center: Offset(r, r), radius: r * 0.78);
    final stroke = r * 0.44;

    void arc(double startDeg, double sweepDeg, Color color) => canvas.drawArc(
      rect,
      startDeg * math.pi / 180,
      sweepDeg * math.pi / 180,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = color,
    );

    arc(-18, -70, const Color(0xFFEA4335));
    arc(-88, -75, const Color(0xFFFBBC05));
    arc(-163, -105, const Color(0xFF34A853));
    arc(92, -110, const Color(0xFF4285F4));
    canvas.drawRect(
      Rect.fromLTWH(r, r - stroke * 0.42, r * 0.86, stroke * 0.84),
      Paint()..color = const Color(0xFF4285F4),
    );
  }

  @override
  bool shouldRepaint(covariant GoogleMark oldDelegate) => false;
}

/// What a developer has to do before the Google button works. Debug builds
/// only: in a release build the button is simply not there.
void showGoogleSetupSheet(BuildContext context) {
  final key = AuthService.missingKey() ?? 'GOOGLE_SERVER_CLIENT_ID';
  final steps = <(String, String?)>[
    ('In Google Cloud Console, open APIs and services, then Credentials.', null),
    (
      'Create an OAuth client of type Android with this package name and the SHA-1 '
          'of the key that signs this build.',
      'com.gymdiet.gymdiet',
    ),
    ('Create a second OAuth client of type Web application. No redirect URIs needed.', null),
    ('Put the Web client ID in .env, then stop the app and run it again.', '$key=...'),
  ];

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.xl, Gap.xl, Gap.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Google sign-in needs a client ID', style: AppType.display(24)),
            Gap.h8,
            Text(
              'This build has no $key, so Google would refuse it. Only the person '
              'who owns the Google Cloud project can create one. This note only '
              'shows in debug builds.',
              style: AppType.body(14, h: 1.45, c: AppColors.textMid),
            ),
            Gap.h24,
            for (final (i, (text, copy)) in steps.indexed) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: AppColors.surfaceHi, shape: BoxShape.circle),
                    child: Text('${i + 1}', style: AppType.metric(13, c: AppColors.limeInk)),
                  ),
                  Gap.w12,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(text, style: AppType.body(14, h: 1.45, c: AppColors.textHi)),
                        if (copy != null) ...[Gap.h8, _CopyLine(copy)],
                      ],
                    ),
                  ),
                ],
              ),
              Gap.h16,
            ],
            Text(
              'Get the SHA-1 with: cd android, then gradlew signingReport. The debug '
              'key is in the "debug" variant. README, Google sign-in, has every step.',
              style: AppType.body(12.5, h: 1.5, c: AppColors.textLow),
            ),
            Gap.h24,
            GdButton(
              label: 'Got it',
              expanded: true,
              style: GdButtonStyle.secondary,
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    ),
  );
}

class _CopyLine extends StatelessWidget {
  const _CopyLine(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceHi,
      borderRadius: Radii.rSm,
      child: InkWell(
        borderRadius: Radii.rSm,
        onTap: () {
          Clipboard.setData(ClipboardData(text: text));
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(const SnackBar(content: Text('Copied')));
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: Gap.sm),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  text,
                  style: AppType.body(13, w: FontWeight.w700, c: AppColors.textHi),
                ),
              ),
              Icon(Icons.copy_rounded, size: 16, color: AppColors.textMid),
            ],
          ),
        ),
      ),
    );
  }
}
