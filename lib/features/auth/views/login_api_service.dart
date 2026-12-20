
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_appauth/flutter_appauth.dart';
import 'package:ferti_360/storage/api_client.dart';
import 'package:ferti_360/storage/storage.dart';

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

  static Map<String, dynamic>? _decodeToken(String token) {
    try {
      final payload = token.split('.')[1];
      return jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(payload))),
      ) as Map<String, dynamic>;
    } catch (e) {
      _log('Token decoding failed: $e');
      return null;
    }
  }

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

    _log('Email login successful.');
    return true;
  }

  // --------------------------------------------------
  // GOOGLE LOGIN
  // --------------------------------------------------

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
  // SAVE ONBOARDING PROFILE
  // --------------------------------------------------

  static Future<Map<String, dynamic>> saveOnboardingProfile({
    required int age,
    required DateTime firstDayOfPeriod,
    required int cycleLength,
    required int periodDuration,
    required List<String> selectedSymptoms,
    required Map<String, List<String>> categorizedSymptoms,
    required String otherIssues,
  }) async {
    _log('Saving onboarding profile.');

    final token = await getIdToken();

    if (token == null || token.isEmpty) {
      throw Exception('ID token is unavailable. Please login again.');
    }

    final claims = _decodeToken(token);

    if (claims == null) {
      throw Exception('Unable to read Cognito user information.');
    }

    final cognitoSub = claims['sub']?.toString();
    final email = claims['email']?.toString();

    if (cognitoSub == null || email == null) {
      throw Exception('Required Cognito user information is missing.');
    }

    final role = await Storage.getRole();

    if (role == null || role.isEmpty) {
      throw Exception('User role is unavailable.');
    }

    final identities = claims['identities'];
    final authProvider = identities is List && identities.isNotEmpty
        ? (identities.first['providerName']?.toString() ?? 'Google')
        : 'EMAIL';

    final fullName = claims['name']?.toString() ??
        claims['given_name']?.toString() ??
        email.split('@').first;

    final patientData = <String, dynamic>{
      'cognitoSub': cognitoSub,
      'email': email,
      'fullName': fullName,
      'role': role,
      'authProvider': authProvider,
      'age': age,
      'first_day_of_period':
      firstDayOfPeriod.toIso8601String().split('T').first,
      'cycle_length': cycleLength,
      'period_duration': periodDuration,
      'selected_symptoms': selectedSymptoms,
      'categorized_symptoms': categorizedSymptoms,
      'other_issues': otherIssues,
      'medications': [],
    };

    final response = await ApiClient.createOrUpdatePatient(
      idToken: token,
      patientData: patientData,
    );

    _log('Onboarding profile saved successfully.');

    // Preserve local profile storage.
    await Storage.saveProfileData(patientData);

    return response;
  }

  // --------------------------------------------------
  // PATIENT PROFILE
  // --------------------------------------------------

  static Future<Map<String, dynamic>?> fetchPatientProfile() async {
    final token = await getIdToken();

    if (token == null || token.isEmpty) {
      throw Exception('ID token is unavailable.');
    }

    final cognitoSub = _decodeToken(token)?['sub']?.toString();

    if (cognitoSub == null || cognitoSub.isEmpty) {
      throw Exception('Cognito user ID is unavailable.');
    }

    try {
      final response = await ApiClient.getPatient(
        idToken: token,
        cognitoSub: cognitoSub,
      );

      final data = response['data'];

      if (data is Map) {
        return Map<String, dynamic>.from(data);
      }

      return null;
    } catch (e) {
      if (e.toString().contains('404') ||
          e.toString().toLowerCase().contains('not found')) {
        _log('Patient profile not found.');
        return null;
      }

      rethrow;
    }
  }

  // --------------------------------------------------
  // LOGIN STATUS
  // --------------------------------------------------

  static Future<bool> isLoggedIn() async {
    final token = await getIdToken();

    if (token == null || token.isEmpty) return false;

    final expiry = _decodeToken(token)?['exp'];

    if (expiry is! num) return false;

    return DateTime.now().millisecondsSinceEpoch <
        expiry.toInt() * 1000;
  }

  // --------------------------------------------------
  // SIGN OUT
  // --------------------------------------------------

  static Future<void> signOut() async {
    await Storage.clearIdToken();
    _log('Signed out locally.');
  }
}
