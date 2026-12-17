import 'dart:convert';

import 'package:hive_ce_flutter/hive_flutter.dart';

/// Thin persistence layer over Hive.
///
/// Everything is stored as JSON-encoded strings rather than typed adapters.
/// That costs a little speed but means **no code generation** — you can add a
/// field to any model and ship it without running build_runner, which keeps the
/// skeleton easy to extend (including by an AI agent editing the models).
///
/// Swapping to a real backend later means reimplementing this one class.
class LocalStore {
  LocalStore._(this._box);

  static const _boxName = 'gymdiet_store';
  final Box<String> _box;

  static LocalStore? _instance;
  static LocalStore get instance {
    final i = _instance;
    if (i == null) {
      throw StateError('LocalStore.init() must be awaited before use.');
    }
    return i;
  }

  static Future<LocalStore> init() async {
    if (_instance != null) return _instance!;
    await Hive.initFlutter();
    final box = await Hive.openBox<String>(_boxName);
    return _instance = LocalStore._(box);
  }

  /// In-memory store for tests — no Flutter bindings, no disk.
  static Future<LocalStore> initForTests() async {
    Hive.init('.gymdiet_test');
    final box = await Hive.openBox<String>(
      '${_boxName}_test_${DateTime.now().microsecondsSinceEpoch}',
    );
    return _instance = LocalStore._(box);
  }

  // ---- Keys ----
  static const kProfile = 'profile';
  static const kRoutines = 'routines';
  static const kSessions = 'sessions';
  static const kActiveSession = 'active_session';
  static const kDietDays = 'diet_days';
  static const kBodyLogs = 'body_logs';
  static const kChallenges = 'challenges';
  static const kStories = 'stories';
  static const kThreads = 'threads';
  static const kReminders = 'reminders';
  static const kCoachChat = 'coach_chat';
  static const kRewards = 'rewards';
  static const kAccount = 'account';
  static const kFriends = 'friends';
  static const kOnboarded = 'onboarded';
  static const kSeeded = 'seeded';
  static const kThemeMode = 'theme_mode';
  static const kVoiceMuted = 'voice_muted';
  static const kPlan = 'home_plan';
  static const kBuilder = 'workout_builder';
  static const kTracks = 'track:';
  static const kLiveActivity = 'live_activity';
  static const kLivePoints = 'live_points:';
  static const kActivityPrefs = 'activity_prefs';
  static const kHeartSensor = 'heart_sensor';
  static const kHealthLinked = 'health_linked';
  static const kHealthDays = 'health_days';
  static const kBodyPhotos = 'body_photos';
  static const kHaptics = 'fx_haptics';
  static const kSounds = 'fx_sounds';

  // ---- Primitive access ----

  bool getBool(String key, {bool fallback = false}) {
    final raw = _box.get(key);
    return raw == null ? fallback : raw == 'true';
  }

  Future<void> putBool(String key, bool value) => _box.put(key, value.toString());

  String? getString(String key) => _box.get(key);

  Future<void> putString(String key, String value) => _box.put(key, value);

  // ---- Object access ----

  Map<String, dynamic>? getMap(String key) {
    final raw = _box.get(key);
    if (raw == null || raw.isEmpty) return null;
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  Future<void> putMap(String key, Map<String, dynamic> value) => _box.put(key, jsonEncode(value));

  List<Map<String, dynamic>> getList(String key) {
    final raw = _box.get(key);
    if (raw == null || raw.isEmpty) return [];
    return (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
  }

  Future<void> putList(String key, List<Map<String, dynamic>> value) =>
      _box.put(key, jsonEncode(value));

  Future<void> delete(String key) => _box.delete(key);

  Future<void> deleteAll(Iterable<String> keys) => _box.deleteAll(keys);

  Iterable<String> keysWith(String prefix) =>
      _box.keys.cast<String>().where((k) => k.startsWith(prefix)).toList();

  /// Wipes everything — used by "Reset all data" in settings.
  Future<void> clear() => _box.clear();
}
