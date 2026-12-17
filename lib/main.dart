import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/feedback/fx.dart';
import 'core/providers/app_providers.dart';
import 'core/utils/env.dart';
import 'data/repositories/local_store.dart';
import 'data/repositories/social_repository.dart';
import 'services/auth/auth_service.dart';
import 'services/notifications/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Phones stay portrait (the dashboards are designed for it); tablets and
  // foldables get every orientation, where the adaptive shell switches to
  // side navigation and centered columns.
  if (!_isLargeScreen()) {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
  }
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
    ),
  );

  // Optional — with no .env the AI layer falls back to the offline coach and
  // sign-in falls back to a local account. Never throws.
  await Env.load();

  // Storage is the one hard requirement — everything else is optional and must
  // not be able to take the app down before `runApp`. A single throw up here
  // leaves the user staring at the launch screen with no UI to explain why, so
  // each optional step gets its own guard rather than one big try block.
  final store = await LocalStore.init();

  await _optional('seed', () => SocialRepository(store).seedIfEmpty());
  await _optional('notifications', () => NotificationService.instance.init());
  await _optional('auth', () => AuthService.instance.init());
  await _optional('sounds', Fx.init);

  runApp(
    ProviderScope(
      overrides: [localStoreProvider.overrideWithValue(store)],
      child: const ForgeApp(),
    ),
  );
}

/// Shortest side >= 600 dp: a tablet or unfolded foldable.
bool _isLargeScreen() {
  final views = WidgetsBinding.instance.platformDispatcher.views;
  if (views.isEmpty) return false;
  final view = views.first;
  final size = view.physicalSize / view.devicePixelRatio;
  return size.shortestSide >= 600;
}

/// Runs one optional startup step. Logs and continues on failure.
///
/// Also capped by a timeout: a native plugin that never completes is
/// indistinguishable from a crash from the user's side, and both should end
/// with the app open rather than a frozen launch screen.
Future<void> _optional(String label, Future<void> Function() step) async {
  try {
    await step().timeout(const Duration(seconds: 10));
  } catch (e) {
    debugPrint('Startup step "$label" skipped: $e');
  }
}
