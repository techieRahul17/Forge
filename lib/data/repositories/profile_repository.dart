import '../models/account.dart';
import '../models/settings.dart';
import '../models/user_profile.dart';
import 'local_store.dart';

class ProfileRepository {
  ProfileRepository(this._store);
  final LocalStore _store;

  // ---- Account ----

  ForgeAccount? loadAccount() {
    final map = _store.getMap(LocalStore.kAccount);
    return map == null ? null : ForgeAccount.fromJson(map);
  }

  Future<void> saveAccount(ForgeAccount account) =>
      _store.putMap(LocalStore.kAccount, account.toJson());

  /// Clears the identity but leaves training history alone — signing out is
  /// not the same as deleting your logs.
  Future<void> clearAccount() => _store.delete(LocalStore.kAccount);

  UserProfile? load() {
    final map = _store.getMap(LocalStore.kProfile);
    return map == null ? null : UserProfile.fromJson(map);
  }

  Future<void> save(UserProfile profile) => _store.putMap(LocalStore.kProfile, profile.toJson());

  bool get isOnboarded => _store.getBool(LocalStore.kOnboarded);

  Future<void> markOnboarded() => _store.putBool(LocalStore.kOnboarded, true);

  ReminderPrefs loadReminders() {
    final map = _store.getMap(LocalStore.kReminders);
    return map == null ? const ReminderPrefs() : ReminderPrefs.fromJson(map);
  }

  Future<void> saveReminders(ReminderPrefs prefs) =>
      _store.putMap(LocalStore.kReminders, prefs.toJson());

  String get themeMode => _store.getString(LocalStore.kThemeMode) ?? 'dark';

  Future<void> saveThemeMode(String mode) => _store.putString(LocalStore.kThemeMode, mode);

  Future<void> resetEverything() => _store.clear();
}
