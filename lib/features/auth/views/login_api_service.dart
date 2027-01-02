import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_appauth/flutter_appauth.dart';
import 'package:ferti_360/features/onboarding/views/user_identity.dart';
import 'package:ferti_360/storage/api_client.dart';
import 'package:ferti_360/storage/storage.dart';

/// Authentication + patient-profile lookup.
///
/// Saving the onboarding profile now lives in `OnboardingApiService`.
class LoginApiService {
  LoginApiService._();

  static final FlutterAppAuth _appAuth = FlutterAppAuth();

  // --------------------------------------------------
  // COGNITO CONFIGURATION
  // --------------------------------------------------

  static const String clientId = '4cvm9lfdvvbec2r4b5nd1jt3t8';

  static const String redirectUrl = 'com.appsleap.fertidx360://callback';

  static const String discoveryUrl =
      'https://cognito-idp.ap-south-1.amazonaws.com/'
      'ap-south-1_sAhAs0SsB/.well-known/openid-configuration';

  static const List<String> scopes = ['openid', 'email', 'profile'];

  // --------------------------------------------------
  // LOGGING
  // --------------------------------------------------

  static void _log(String message) {
    debugPrint('[LoginApiService] $message');
  }

  // --------------------------------------------------
  // TOKEN MANAGEMENT
  // --------------------------------------------------

  static Future<void> _saveIdToken(String? token) async {
    if (token == null || token.isEmpty) {
      throw Exception('Cognito ID token is missing.');
    }

    await Storage.saveIdToken(token);
    _log('ID token saved.');
  }

  static Future<String?> getIdToken() => Storage.getIdToken();

  // --------------------------------------------------
  // MANUAL EMAIL/PASSWORD LOGIN
  // --------------------------------------------------

  static Future<bool> loginWithEmail({
    required String email,
    required String password,
    required String role,
  }) async {
    _log('Email login started.');

    if (email.trim().isEmpty || password.isEmpty) {
      throw Exception('Email and password are required.');
    }

    final response = await ApiClient.cognitoRequest(
      target: 'InitiateAuth',
      body: {
        'AuthFlow': 'USER_PASSWORD_AUTH',
        'ClientId': clientId,
        'AuthParameters': {
          'USERNAME': email.trim(),
          'PASSWORD': password,
        },
      },
    );

    if (response.containsKey('ChallengeName')) {
      throw Exception(
        'Additional authentication required: ${response['ChallengeName']}',
      );
    }

    final authResult = response['AuthenticationResult'];

    if (authResult is! Map) {
      throw Exception('Cognito authentication result is missing.');
    }

    await _saveIdToken(authResult['IdToken']?.toString());
    await Storage.saveRole(role);
    // Fallback for onboarding when the token has no email claim.
    await Storage.saveEmail(email.trim());

    _log('Email login successful.');
    return true;
  }

  // --------------------------------------------------
  // GOOGLE LOGIN
  // --------------------------------------------------

  /// Returns false when the user cancels the Google flow.
  static Future<bool> loginWithGoogle({
    required String role,
  }) async {
    try {
      final result = await _appAuth.authorizeAndExchangeCode(
        AuthorizationTokenRequest(
          clientId,
          redirectUrl,
          discoveryUrl: discoveryUrl,
          scopes: scopes,
          additionalParameters: {'identity_provider': 'Google'},
        ),
      );

      if (result == null) return false;

      await _saveIdToken(result.idToken);
      await Storage.saveRole(role);

      _log('Google login successful.');
      return true;
    } on FlutterAppAuthUserCancelledException {
      _log('Google login cancelled.');
      return false;
    }
  }

  // --------------------------------------------------
  // PATIENT PROFILE
  // --------------------------------------------------

  /// Fetches the patient profile, logs the complete response body and caches
  /// the profile in [Storage] right after it is received.
  ///
  /// Returns null when the patient has no profile yet (HTTP 404 / not found).
  /// Any other failure (network, 5xx, auth) is rethrown so the caller does NOT
  /// mistake it for "new user".
  static Future<Map<String, dynamic>?> fetchPatientProfile() async {
    final token = await getIdToken();

    if (token == null || token.isEmpty) {
      throw Exception('ID token is unavailable.');
    }

    final claims = JwtClaims.decode(token);
    final cognitoSub = claims?['sub']?.toString();

    if (cognitoSub == null || cognitoSub.isEmpty) {
      throw Exception('Cognito user ID is unavailable.');
    }

    try {
      final response = await ApiClient.getPatient(
        idToken: token,
        cognitoSub: cognitoSub,
      );

      _logResponseBody(response);

      final data = response['data'];

      if (data is Map) {
        final profile = Map<String, dynamic>.from(data);
        await _cacheProfile(profile);
        return profile;
      }

      return null;
    } catch (e) {
      final notFound = (e is ApiException && e.statusCode == 404) ||
          e.toString().contains('404') ||
          e.toString().toLowerCase().contains('not found');

      if (notFound) {
        _log('Patient profile not found.');
        return null;
      }

      rethrow;
    }
  }

  /// Logs the complete response body. Debug builds only: it contains health
  /// data, so it is never printed in release builds.
  static void _logResponseBody(Map<String, dynamic> response) {
    if (!kDebugMode) return;

    try {
      _log('Patient profile response body: ${jsonEncode(response)}');
    } catch (_) {
      _log('Patient profile response body: $response');
    }
  }

  /// Saves the fetched profile locally. A cache failure must not break login,
  /// because the profile was already fetched successfully.
  static Future<void> _cacheProfile(Map<String, dynamic> profile) async {
    try {
      await Storage.saveProfileData(profile);
      _log('Patient profile saved to local storage.');
    } catch (e) {
      _log('Failed to save patient profile locally: $e');
    }
  }

  // --------------------------------------------------
  // LOGIN STATUS
  // --------------------------------------------------

  static Future<bool> isLoggedIn() async {
    final token = await getIdToken();

    if (token == null || token.isEmpty) return false;

    final claims = JwtClaims.decode(token);
    if (claims == null) return false;

    return !JwtClaims.isExpired(claims);
  }

  /// Returns true if Cognito confirmed the account without a code.
  static Future<bool> signUp(
      String email,
      String password, {
        required String name,
      }) async {
    final response = await ApiClient.cognitoRequest(
      target: 'SignUp',
      body: {
        'ClientId': clientId,
        'Username': email,
        'Password': password,
        'UserAttributes': [
          {'Name': 'email', 'Value': email},
          {'Name': 'name', 'Value': name},
        ],
      },
    );

    return response['UserConfirmed'] == true;
  }

  static Future<void> confirmSignUp(String email, String code) async {
    await ApiClient.cognitoRequest(
      target: 'ConfirmSignUp',
      body: {
        'ClientId': clientId,
        'Username': email,
        'ConfirmationCode': code,
      },
    );
  }

  static Future<void> resendCode(String email) async {
    await ApiClient.cognitoRequest(
      target: 'ResendConfirmationCode',
      body: {'ClientId': clientId, 'Username': email},
    );
  }

  // --------------------------------------------------
  // SIGN OUT
  // --------------------------------------------------

  static Future<void> signOut() async {
    await Storage.clearIdToken();
    await Storage.clearEmail();
    _log('Signed out locally.');
  }
}
