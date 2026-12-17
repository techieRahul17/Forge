/// The signed-in identity.
///
/// Kept separate from `UserProfile`: the account is *who you are* (a Google
/// identity, or a local guest), while the profile is *what your body is doing*.
/// Signing out should never destroy training history, and that separation is
/// what makes it safe.
class ForgeAccount {
  const ForgeAccount({
    required this.id,
    required this.name,
    this.email = '',
    this.photoUrl = '',
    this.provider = AuthProvider.guest,
    this.signedInAt,
  });

  final String id;
  final String name;
  final String email;
  final String photoUrl;
  final AuthProvider provider;
  final DateTime? signedInAt;

  bool get isGuest => provider == AuthProvider.guest;
  bool get hasPhoto => photoUrl.isNotEmpty;

  /// Initials for the fallback avatar when there is no Google photo.
  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1)).toUpperCase();
  }

  /// A local-only identity, for people who would rather not sign in.
  factory ForgeAccount.guest({String name = 'Athlete'}) =>
      ForgeAccount(id: 'guest', name: name, signedInAt: DateTime.now());

  ForgeAccount copyWith({String? name, String? photoUrl}) => ForgeAccount(
    id: id,
    name: name ?? this.name,
    email: email,
    photoUrl: photoUrl ?? this.photoUrl,
    provider: provider,
    signedInAt: signedInAt,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'email': email,
    'photoUrl': photoUrl,
    'provider': provider.name,
    'signedInAt': signedInAt?.toIso8601String(),
  };

  factory ForgeAccount.fromJson(Map<dynamic, dynamic> j) => ForgeAccount(
    id: j['id'] as String,
    name: j['name'] as String? ?? 'Athlete',
    email: j['email'] as String? ?? '',
    photoUrl: j['photoUrl'] as String? ?? '',
    provider: AuthProvider.values.byName(j['provider'] as String? ?? 'guest'),
    signedInAt: j['signedInAt'] == null ? null : DateTime.parse(j['signedInAt'] as String),
  );
}

enum AuthProvider { google, guest }

extension AuthProviderX on AuthProvider {
  String get label => switch (this) {
    AuthProvider.google => 'Google',
    AuthProvider.guest => 'Local account',
  };
}

/// Why a sign-in attempt did not produce an account.
///
/// Modelled explicitly rather than thrown as a raw platform exception, because
/// the three cases need very different UI: cancelling is not an error, a
/// misconfigured OAuth client is a *developer* problem the user cannot fix, and
/// everything else is worth a retry button.
enum AuthFailure { cancelled, notConfigured, wrongKey, noAccount, network, unknown }

extension AuthFailureX on AuthFailure {
  String get message => switch (this) {
    AuthFailure.cancelled => 'Sign-in cancelled.',
    AuthFailure.notConfigured =>
      'Google sign-in is not set up for this build yet. Keep going with a local '
          'account. Nothing is lost, and you can link Google later from Profile.',
    AuthFailure.wrongKey =>
      'Google did not recognise this copy of the app. The Android OAuth client '
          'needs this build\'s package name and SHA-1. See README, Google sign-in.',
    AuthFailure.noAccount =>
      'There is no Google account on this phone yet. Add one in Settings, '
          'Passwords and accounts, then try again.',
    AuthFailure.network => 'Could not reach Google. Check your connection and try again.',
    AuthFailure.unknown => 'Sign-in failed. Please try again.',
  };
}

class AuthException implements Exception {
  const AuthException(this.failure, [this.detail = '']);
  final AuthFailure failure;
  final String detail;

  @override
  String toString() => 'AuthException(${failure.name}): $detail';
}
