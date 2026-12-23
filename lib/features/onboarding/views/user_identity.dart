import 'dart:convert';

/// Decodes the payload of a JWT (no signature verification – the backend
/// verifies the token; the app only reads claims for display/payload building).
class JwtClaims {
  JwtClaims._();

  static Map<String, dynamic>? decode(String token) {
    try {
      final parts = token.split('.');
      if (parts.length < 2) return null;
      final payload =
      utf8.decode(base64Url.decode(base64Url.normalize(parts[1])));
      final json = jsonDecode(payload);
      return json is Map<String, dynamic> ? json : null;
    } catch (_) {
      return null;
    }
  }

  /// True when the `exp` claim is missing or already in the past.
  static bool isExpired(Map<String, dynamic> claims, {DateTime? now}) {
    final exp = claims['exp'];
    if (exp is! num) return true;
    final current = (now ?? DateTime.now()).millisecondsSinceEpoch;
    return current >= exp.toInt() * 1000;
  }
}

/// Who the signed-in user is, derived from the Cognito ID token.
///
/// * Google sign-in  -> `fullName` is the user's first name (`given_name`),
///   `email` is the Google account email.
/// * Email sign-in   -> `email` is the token email (or the email typed on the
///   sign-in screen as a fallback); `fullName` is the first name when the token
///   has one, otherwise the part of the email before `@`.
class UserIdentity {
  const UserIdentity({
    required this.cognitoSub,
    required this.email,
    required this.fullName,
    required this.authProvider,
  });

  final String cognitoSub;
  final String email;
  final String fullName;
  final String authProvider;

  /// Returns null when the minimum required information (sub + email) is
  /// missing.
  static UserIdentity? fromClaims(
      Map<String, dynamic> claims, {
        String? fallbackEmail,
      }) {
    final sub = _clean(claims['sub']);
    final email = _clean(claims['email']) ?? _clean(fallbackEmail);
    if (sub == null || email == null) return null;

    return UserIdentity(
      cognitoSub: sub,
      email: email,
      fullName: _firstName(claims) ?? email.split('@').first,
      authProvider: _provider(claims),
    );
  }

  static String? _clean(Object? value) {
    final text = value?.toString().trim();
    return (text == null || text.isEmpty) ? null : text;
  }

  static String? _firstName(Map<String, dynamic> claims) {
    final given = _clean(claims['given_name']);
    if (given != null) return given;
    final full = _clean(claims['name']);
    return full?.split(RegExp(r'\s+')).first;
  }

  static String _provider(Map<String, dynamic> claims) {
    final identities = claims['identities'];
    if (identities is List && identities.isNotEmpty) {
      final first = identities.first;
      if (first is Map) return _clean(first['providerName']) ?? 'Google';
      return 'Google';
    }
    return 'cognito';
  }
}
