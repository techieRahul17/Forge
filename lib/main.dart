import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/providers/app_providers.dart';
import 'data/repositories/local_store.dart';
import 'data/repositories/social_repository.dart';
import 'services/notifications/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: Colors.transparent,
  ));

  // Optional — with no .env the AI layer falls back to the offline coach.
  try {
    await dotenv.load(fileName: '.env');
  } catch (_) {
    debugPrint('No .env found — AI coach running in offline mode.');
  }

  final store = await LocalStore.init();
  await SocialRepository(store).seedIfEmpty();
  await NotificationService.instance.init();

  runApp(
    ProviderScope(
      overrides: [localStoreProvider.overrideWithValue(store)],
      child: const ForgeApp(),
    ),
  );
}
