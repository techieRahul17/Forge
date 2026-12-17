import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../utils/env.dart';
import '../../data/repositories/diet_repository.dart';
import '../../data/repositories/local_store.dart';
import '../../data/repositories/profile_repository.dart';
import '../../data/repositories/friends_repository.dart';
import '../../data/repositories/progress_repository.dart';
import '../../data/repositories/rewards_repository.dart';
import '../../data/repositories/social_repository.dart';
import '../../data/repositories/workout_repository.dart';
import '../../services/ai/ai_client.dart';
import '../../services/ai/anthropic_client.dart';
import '../../services/ai/offline_coach.dart';
import '../../services/notifications/notification_service.dart';

/// Infrastructure wiring.
///
/// `main()` overrides [localStoreProvider] with the initialised store, so no
/// provider below ever has to deal with async setup.
final localStoreProvider = Provider<LocalStore>(
  (ref) => throw UnimplementedError('Override localStoreProvider in main().'),
);

final profileRepositoryProvider = Provider(
  (ref) => ProfileRepository(ref.watch(localStoreProvider)),
);

final workoutRepositoryProvider = Provider(
  (ref) => WorkoutRepository(ref.watch(localStoreProvider)),
);

final dietRepositoryProvider = Provider((ref) => DietRepository(ref.watch(localStoreProvider)));

final progressRepositoryProvider = Provider(
  (ref) => ProgressRepository(ref.watch(localStoreProvider)),
);

final socialRepositoryProvider = Provider((ref) => SocialRepository(ref.watch(localStoreProvider)));

final rewardsRepositoryProvider = Provider(
  (ref) => RewardsRepository(ref.watch(localStoreProvider)),
);

final friendsRepositoryProvider = Provider(
  (ref) => FriendsRepository(ref.watch(localStoreProvider)),
);

final notificationServiceProvider = Provider((ref) => NotificationService.instance);

/// The AI backend.
///
/// Two ways to reach Claude, from `.env`:
///  * `AI_BASE_URL`: your own proxy, which holds the key on a server. Use this
///    for anything you publish. See docs/RELEASE.md.
///  * `ANTHROPIC_API_KEY`: the key itself, for development only, because it
///    ships inside the app for anyone to read.
/// With neither, the offline rule engine takes over so every AI surface still
/// works. Override this provider in tests with a fake to keep them hermetic.
final aiClientProvider = Provider<AiClient>((ref) {
  final proxy = Env.get('AI_BASE_URL');
  final key = Env.get('ANTHROPIC_API_KEY');
  if (proxy == null && key == null) return const OfflineCoach();

  final client = AnthropicClient(
    apiKey: key ?? '',
    model: Env.getOr('ANTHROPIC_MODEL', AnthropicClient.defaultModel),
    baseUrl: proxy ?? AnthropicClient.directUrl,
  );
  ref.onDispose(client.dispose);
  return client;
});

/// The always-available fallback, kept as its own provider so a screen can use
/// the deterministic lines (celebrate/daily/nudge) without a network round-trip
/// even when a cloud client is configured.
final offlineCoachProvider = Provider((ref) => const OfflineCoach());
