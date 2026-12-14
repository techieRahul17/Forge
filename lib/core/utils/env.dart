import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Safe access to `.env`.
///
/// `dotenv.maybeGet` is only "maybe" about the *key* — it still throws
/// `NotInitializedError` if the file never loaded, and `dotenv.load` throws on a
/// **missing or empty** `.env`. An empty `.env` is the normal state of a fresh
/// clone, so reading config used to be able to take the whole app down before
/// `runApp` ever ran.
///
/// Everything that reads configuration goes through here instead. Config is
/// optional by design in FORGE — no key should ever be load-bearing for the app
/// starting.
abstract final class Env {
  static bool _loaded = false;

  /// Loads `.env` if there is one. Never throws.
  static Future<void> load() async {
    try {
      await dotenv.load(fileName: '.env');
      _loaded = dotenv.isInitialized;
    } catch (e) {
      _loaded = false;
      debugPrint('No usable .env — running on defaults. ($e)');
    }
  }

  /// The value for [key], or null when absent, blank, or unloadable.
  static String? get(String key) {
    if (!_loaded) return null;
    try {
      final value = dotenv.maybeGet(key);
      if (value == null) return null;
      final trimmed = value.trim();
      return trimmed.isEmpty ? null : trimmed;
    } catch (_) {
      return null;
    }
  }

  static String getOr(String key, String fallback) => get(key) ?? fallback;

  static bool has(String key) => get(key) != null;
}
