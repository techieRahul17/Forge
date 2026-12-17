import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../core/utils/env.dart';
import '../../data/models/account.dart';

/// Google Sign-In, wrapped so the rest of the app never imports the plugin.
///
/// Two design decisions matter here:
///
///  * **Sign-in is optional.** Google OAuth needs client IDs that only the
///    project owner can create, so a fresh clone cannot sign in. [isAvailable]
///    is true only when this platform has the ID it needs, and the UI offers a
///    local account either way. Training data is local regardless.
///  * **Failures are modelled, not thrown raw.** [AuthFailure] separates "the
///    user tapped back" from "this build has no OAuth client" from "the signing
///    key is not registered", because each needs different words.
class AuthService {
  AuthService._();

  static final AuthService instance = AuthService._();

  bool _initialised = false;
  bool _configured = false;

  /// The client ID this platform cannot sign in without, or null when it has
  /// what it needs. Android identifies itself by package and SHA-1, but the
  /// Credential Manager still asks for the *Web* client ID; web and iOS need
  /// their own client ID.
  static String? missingKey() {
    if (kIsWeb) return Env.has('GOOGLE_CLIENT_ID') ? null : 'GOOGLE_CLIENT_ID';
    return switch (defaultTargetPlatform) {
      TargetPlatform.android =>
        Env.has('GOOGLE_SERVER_CLIENT_ID') ? null : 'GOOGLE_SERVER_CLIENT_ID',
      TargetPlatform.iOS ||
      TargetPlatform.macOS => Env.has('GOOGLE_CLIENT_ID') ? null : 'GOOGLE_CLIENT_ID',
      _ => 'a supported platform',
    };
  }

  /// Web cannot open Google's sign-in from our own button: Google draws the
  /// button and reports the result on [signIns].
  bool get usesGoogleButton => kIsWeb;

  /// Whether Google sign-in can actually be attempted.
  ///
  /// Read during build, so it must never throw: on a platform with no
  /// implementation `supportsAuthenticate()` raises rather than returning false.
  bool get isAvailable {
    if (!_configured || missingKey() != null) return false;
    if (usesGoogleButton) return true;
    try {
      return GoogleSignIn.instance.supportsAuthenticate();
    } catch (_) {
      return false;
    }
  }

  /// Accounts signed in through Google's own button on web.
  Stream<ForgeAccount> get signIns {
    if (!_configured) return const Stream.empty();
    return GoogleSignIn.instance.authenticationEvents
        .where((e) => e is GoogleSignInAuthenticationEventSignIn)
        .map((e) => _map((e as GoogleSignInAuthenticationEventSignIn).user))
        .handleError((Object e) => debugPrint('Google sign-in event failed: $e'));
  }

  /// Must be awaited once, before any other method. Safe to call twice.
  Future<void> init() async {
    if (_initialised) return;
    _initialised = true;
    if (missingKey() != null) {
      debugPrint('Google sign-in off: ${missingKey()} is not set in .env');
      return;
    }

    try {
      await GoogleSignIn.instance
          .initialize(
            clientId: Env.get('GOOGLE_CLIENT_ID'),
            serverClientId: kIsWeb ? null : Env.get('GOOGLE_SERVER_CLIENT_ID'),
          )
          // A plugin that never completes must not hold the splash screen
          // hostage. If it is that slow, it is not usable anyway.
          .timeout(const Duration(seconds: 8));
      _configured = true;
    } catch (e) {
      _configured = false;
      debugPrint('Google sign-in unavailable: $e');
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
    if (!_configured || usesGoogleButton) {
      throw AuthException(AuthFailure.notConfigured, missingKey() ?? 'initialize() failed');
    }
    if (!GoogleSignIn.instance.supportsAuthenticate()) {
      throw const AuthException(AuthFailure.notConfigured, 'authenticate() unsupported');
    }

    try {
      final account = await GoogleSignIn.instance.authenticate(
        scopeHint: const ['email', 'profile'],
      );
      return _map(account);
    } on GoogleSignInException catch (e) {
      final detail = e.description ?? e.code.name;
      debugPrint('Google sign-in failed: ${e.code.name} $detail');
      throw AuthException(failureFor(e.code, detail), detail);
    } catch (e) {
      throw AuthException(AuthFailure.unknown, '$e');
    }
  }

  /// What a plugin error means for the person holding the phone.
  ///
  /// Android's Credential Manager reports an unregistered signing key in more
  /// than one way: as "[28444] Developer console is not set up correctly", or
  /// as a cancel with "[16] Account reauth failed". Both mean the SHA-1 or the
  /// package name in Google Cloud does not match this build.
  @visibleForTesting
  static AuthFailure failureFor(GoogleSignInExceptionCode code, String detail) {
    final d = detail.toLowerCase();
    if (d.contains('28444') || d.contains('developer console') || d.contains('[16]')) {
      return AuthFailure.wrongKey;
    }
    if (d.contains('no credential')) return AuthFailure.noAccount;
    return switch (code) {
      GoogleSignInExceptionCode.canceled => AuthFailure.cancelled,
      GoogleSignInExceptionCode.interrupted => AuthFailure.network,
      GoogleSignInExceptionCode.clientConfigurationError ||
      GoogleSignInExceptionCode.providerConfigurationError => AuthFailure.notConfigured,
      _ => AuthFailure.unknown,
    };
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
