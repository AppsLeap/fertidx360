
import 'package:flutter/foundation.dart';

import 'cognito_auth_service.dart';
import 'package:ferti_360/storage/storage.dart';

class Authentication {
  Authentication._();

  // --------------------------------------------------
  // LOGGING
  // --------------------------------------------------

  static void _log(String message) {
    debugPrint('[Authentication] $message');
  }

  // --------------------------------------------------
  // EMAIL AND PASSWORD AUTHENTICATION
  // --------------------------------------------------

  static Future<Map<String, dynamic>?> authenticate({
    required String email,
    required String password,
    required String role,
  }) async {
    _log('Email/password authentication started.');
    _log('Email: $email');
    _log('Role: $role');

    try {
      final bool success =
      await CognitoAuthService.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      if (!success) {
        _log('Email/password authentication unsuccessful.');
        return null;
      }

      await Storage.saveRole(role);

      _log('Email/password authentication successful.');
      _log('Cognito tokens received and stored securely.');

      return {
        'authenticated': true,
      };
    } catch (e, stackTrace) {
      _log('Email/password authentication failed: $e');
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    }
  }

  // --------------------------------------------------
  // GOOGLE AUTHENTICATION
  // --------------------------------------------------

  static Future<bool> authenticateWithGoogle({
    required String role,
  }) async {
    _log('Google authentication started.');
    _log('Role: $role');

    try {
      final bool success =
      await CognitoAuthService.signInWithGoogle();

      if (!success) {
        _log('Google authentication unsuccessful.');
        return false;
      }

      await Storage.saveRole(role);

      _log('Google authentication successful.');
      _log('Cognito tokens received and stored securely.');

      return true;
    } catch (e, stackTrace) {
      _log('Google authentication failed: $e');
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    }
  }

  // --------------------------------------------------
  // AUTHENTICATION STATUS
  // --------------------------------------------------

  static Future<bool> isLoggedIn() async {
    try {
      final bool loggedIn =
      await CognitoAuthService.isLoggedIn();

      _log('Login status checked: $loggedIn');

      return loggedIn;
    } catch (e) {
      _log('Login status check failed: $e');
      return false;
    }
  }

  // --------------------------------------------------
  // TOKEN RETRIEVAL
  // --------------------------------------------------

  // Access token
  static Future<String?> getAccessToken() async {
    try {
      final token =
      await CognitoAuthService.getAccessToken();

      _log(
        token != null
            ? 'Access token retrieved.'
            : 'Access token unavailable.',
      );

      return token;
    } catch (e, stackTrace) {
      _log('Access token retrieval failed: $e');
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    }
  }

  // ID token
  static Future<String?> getIdToken() async {
    try {
      final token =
      await CognitoAuthService.getIdToken();

      _log(
        token != null
            ? 'ID token retrieved.'
            : 'ID token unavailable.',
      );

      return token;
    } catch (e, stackTrace) {
      _log('ID token retrieval failed: $e');
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    }
  }

  // Refresh token
  static Future<String?> getRefreshToken() async {
    try {
      final token =
      await CognitoAuthService.getRefreshToken();

      _log(
        token != null
            ? 'Refresh token retrieved.'
            : 'Refresh token unavailable.',
      );

      return token;
    } catch (e, stackTrace) {
      _log('Refresh token retrieval failed: $e');
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    }
  }

  // Retrieve all tokens together.
  // Do not print or log the returned values.
  static Future<Map<String, String?>> getAllTokens() async {
    _log('Retrieving authentication tokens.');

    final accessToken = await getAccessToken();
    final idToken = await getIdToken();
    final refreshToken = await getRefreshToken();

    return {
      'access_token': accessToken,
      'id_token': idToken,
      'refresh_token': refreshToken,
    };
  }

  // --------------------------------------------------
  // PROFILE MANAGEMENT
  // --------------------------------------------------

  static Future<Map<String, dynamic>?> fetchAndCacheProfile() async {
    try {
      _log('Fetching locally stored profile.');

      final profileData =
      await Storage.getProfileData();

      if (profileData == null) {
        _log('No locally stored profile found.');
      } else {
        _log('Profile retrieved successfully.');
      }

      return profileData;
    } catch (e, stackTrace) {
      _log('Profile retrieval failed: $e');
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    }
  }

  static Future<void> saveOnboardingProfile({
    required int age,
    required DateTime firstDayOfPeriod,
    required int cycleLength,
    required int periodDuration,
    required List<String> selectedSymptoms,
    required Map<String, List<String>> categorizedSymptoms,
    required String otherIssues,
  }) async {
    _log('Saving onboarding profile locally.');

    try {
      final profileData = {
        'age': age,
        'first_day_of_period':
        firstDayOfPeriod.toIso8601String().split('T')[0],
        'cycle_length': cycleLength,
        'period_duration': periodDuration,
        'selected_symptoms': selectedSymptoms,
        'categorized_symptoms': categorizedSymptoms,
        'other_issues': otherIssues,
      };

      await Storage.saveProfileData(profileData);

      _log('Onboarding profile saved successfully.');
    } catch (e, stackTrace) {
      _log('Onboarding profile save failed: $e');
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    }
  }

  static bool isProfileComplete(
      Map<String, dynamic> profileData,
      ) {
    final bool complete =
        profileData['age'] != null &&
            profileData['first_day_of_period'] != null &&
            profileData['cycle_length'] != null &&
            profileData['period_duration'] != null;

    _log('Profile completion status: $complete');

    return complete;
  }

  // --------------------------------------------------
  // SIGN OUT
  // --------------------------------------------------

  static Future<void> signOut() async {
    _log('Sign-out started.');

    try {
      await CognitoAuthService.signOutLocal();

      await Storage.clearProfileData();

      _log('Local sign-out completed successfully.');
    } catch (e, stackTrace) {
      _log('Sign-out failed: $e');
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    }
  }
}
