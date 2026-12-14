import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../core/utils/env.dart';
import '../../data/models/account.dart';

/// Google Sign-In, wrapped so the rest of the app never imports the plugin.
///
/// Two design decisions matter here:
///
///  * **Sign-in is optional.** Google OAuth needs a client ID that only the
///    project owner can create, so a fresh clone cannot sign in. Rather than
///    hard-failing, [isAvailable] reports whether the build is configured and
///    the UI offers a local guest account instead. The app is fully usable
///    either way — training data is local regardless.
///  * **Failures are modelled, not thrown raw.** [AuthFailure] separates "the
///    user tapped back" from "this build has no OAuth client", because those
///    need completely different UI.
class AuthService {
  AuthService._();

  static final AuthService instance = AuthService._();

  bool _initialised = false;
  bool _configured = false;

  /// Whether interactive Google sign-in can actually be attempted.
  ///
  /// Read during build, so it must never throw — on a platform with no
  /// implementation `supportsAuthenticate()` raises rather than returning false.
  bool get isAvailable {
    if (!_configured) return false;
    try {
      return GoogleSignIn.instance.supportsAuthenticate();
    } catch (_) {
      return false;
    }
  }

  /// Must be awaited once, before any other method. Safe to call twice.
  Future<void> init() async {
    if (_initialised) return;
    _initialised = true;

    try {
      // Android reads the client ID from its platform config; web/desktop need
      // it passed in. Both are optional — absence just means "guest only".
      await GoogleSignIn.instance
          .initialize(
            clientId: Env.get('GOOGLE_CLIENT_ID'),
            serverClientId: Env.get('GOOGLE_SERVER_CLIENT_ID'),
          )
          // A plugin that never completes must not hold the splash screen
          // hostage. If it is that slow, it is not usable anyway.
          .timeout(const Duration(seconds: 8));
      _configured = true;
    } catch (e) {
      // A missing or malformed OAuth client lands here. Not fatal — the guest
      // path stays open.
      _configured = false;
      debugPrint('Google Sign-In unavailable: $e');
    }
  }

  /// Restores a previous session without showing any UI. Returns null when
  /// there is nothing to restore.
  Future<ForgeAccount?> restore() async {
    if (!_configured) return null;
    try {
      final account = await GoogleSignIn.instance.attemptLightweightAuthentication()?.timeout(
        const Duration(seconds: 6),
      );
      return account == null ? null : _map(account);
    } catch (e) {
      debugPrint('Silent sign-in skipped: $e');
      return null;
    }
  }

  /// Interactive sign-in. Throws [AuthException] on every non-success path.
  Future<ForgeAccount> signIn() async {
    if (!_configured) {
      throw const AuthException(AuthFailure.notConfigured, 'initialize() failed');
    }
    if (!GoogleSignIn.instance.supportsAuthenticate()) {
      throw const AuthException(
        AuthFailure.notConfigured,
        'Platform does not support interactive authenticate().',
      );
    }

    try {
      final account = await GoogleSignIn.instance.authenticate(
        scopeHint: const ['email', 'profile'],
      );
      return _map(account);
    } on GoogleSignInException catch (e) {
      throw AuthException(switch (e.code) {
        GoogleSignInExceptionCode.canceled => AuthFailure.cancelled,
        GoogleSignInExceptionCode.interrupted => AuthFailure.network,
        GoogleSignInExceptionCode.clientConfigurationError ||
        GoogleSignInExceptionCode.providerConfigurationError => AuthFailure.notConfigured,
        _ => AuthFailure.unknown,
      }, e.description ?? e.code.name);
    } catch (e) {
      throw AuthException(AuthFailure.unknown, '$e');
    }
  }

  Future<void> signOut() async {
    if (!_configured) return;
    try {
      await GoogleSignIn.instance.signOut();
    } catch (e) {
      debugPrint('Sign-out failed: $e');
    }
  }

  /// Revokes the app's access entirely, not just this session.
  Future<void> disconnect() async {
    if (!_configured) return;
    try {
      await GoogleSignIn.instance.disconnect();
    } catch (e) {
      debugPrint('Disconnect failed: $e');
    }
  }

  ForgeAccount _map(GoogleSignInAccount a) => ForgeAccount(
    id: a.id,
    // Google accounts without a display name fall back to the email local
    // part, so onboarding always has something to greet.
    name: (a.displayName?.trim().isNotEmpty ?? false)
        ? a.displayName!.trim()
        : a.email.split('@').first,
    email: a.email,
    photoUrl: a.photoUrl ?? '',
    provider: AuthProvider.google,
    signedInAt: DateTime.now(),
  );
}
