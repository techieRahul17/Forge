import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../../../data/models/account.dart';
import '../../../data/repositories/profile_repository.dart';
import '../../../services/auth/auth_service.dart';

final authServiceProvider = Provider((ref) => AuthService.instance);

/// Whether this build can actually offer Google sign-in. The sign-in screen
/// reads it to decide between showing the button and explaining why it is
/// missing.
final googleAvailableProvider = Provider<bool>((ref) => ref.watch(authServiceProvider).isAvailable);

class AuthNotifier extends StateNotifier<ForgeAccount?> {
  AuthNotifier(this._repo, this._auth) : super(_repo.loadAccount());

  final ProfileRepository _repo;
  final AuthService _auth;

  bool get isSignedIn => state != null;

  Future<void> _commit(ForgeAccount account) async {
    await _repo.saveAccount(account);
    state = account;
  }

  /// Interactive Google sign-in. Rethrows [AuthException] so the screen can
  /// distinguish "cancelled" from "misconfigured".
  Future<ForgeAccount> signInWithGoogle() async {
    final account = await _auth.signIn();
    await _commit(account);
    return account;
  }

  /// Local-only identity. Everything in FORGE works without an account; this
  /// exists so a missing OAuth client never blocks the door.
  Future<ForgeAccount> continueAsGuest({String name = 'Athlete'}) async {
    final account = ForgeAccount.guest(name: name);
    await _commit(account);
    return account;
  }

  /// Restores a Google session silently at launch. Only upgrades a stored
  /// guest-to-Google mismatch, never downgrades — if the stored account is a
  /// guest, that was a deliberate choice and we keep it.
  Future<void> restore() async {
    if (state != null && !state!.isGuest) {
      final refreshed = await _auth.restore();
      if (refreshed != null) await _commit(refreshed);
    }
  }

  /// Keeps the account display name in step when the user renames themselves
  /// during onboarding.
  Future<void> rename(String name) async {
    final current = state;
    if (current == null || name.trim().isEmpty) return;
    await _commit(current.copyWith(name: name.trim()));
  }

  /// Signs out of Google and drops the stored identity. Training data is
  /// untouched — see [ProfileRepository.clearAccount].
  Future<void> signOut() async {
    await _auth.signOut();
    await _repo.clearAccount();
    state = null;
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, ForgeAccount?>(
  (ref) => AuthNotifier(ref.watch(profileRepositoryProvider), ref.watch(authServiceProvider)),
);

/// The name to show for "me" everywhere — profile first, then the account.
final myDisplayNameProvider = Provider<String>((ref) {
  final account = ref.watch(authProvider);
  return account?.name ?? 'You';
});
