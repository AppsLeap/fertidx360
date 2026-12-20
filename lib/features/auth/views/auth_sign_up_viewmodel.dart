
import 'package:flutter/foundation.dart';
import 'login_api_service.dart';

class AuthSignupViewModel {
  void _log(String message) {
    debugPrint('[AuthSignupViewModel] $message');
  }

  /// Email/password authentication.
  Future<Map<String, dynamic>?> loginWithEmail({
    required String email,
    required String password,
    required String role,
  }) async {
    try {
      _log('Starting email authentication.');

      final bool success = await LoginApiService.loginWithEmail(
        email: email,
        password: password,
        role: role,
      );

      if (!success) {
        throw Exception('Email/password authentication failed.');
      }

      _log('Email authentication successful.');

      return await _fetchPatientProfile();
    } catch (e, stackTrace) {
      _log('Email authentication failed: $e');
      _log('Stack trace: $stackTrace');
      rethrow;
    }
  }

  /// Google authentication.
  Future<Map<String, dynamic>?> loginWithGoogle({
    required String role,
  }) async {
    try {
      _log('Starting Google authentication.');

      final bool success =
      await LoginApiService.loginWithGoogle(role: role);

      if (!success) {
        throw Exception('Google sign-in was not completed.');
      }

      _log('Google authentication successful.');

      return await _fetchPatientProfile();
    } catch (e, stackTrace) {
      _log('Google authentication failed: $e');
      _log('Stack trace: $stackTrace');
      rethrow;
    }
  }

  /// Retrieves patient profile through LoginApiService.
  Future<Map<String, dynamic>?> _fetchPatientProfile() async {
    try {
      _log('Requesting patient profile.');

      final Map<String, dynamic>? profileData =
      await LoginApiService.fetchPatientProfile();

      if (profileData == null) {
        _log('Patient profile does not exist.');
        return null;
      }

      _log('Patient profile retrieved successfully.');
      return profileData;
    } catch (e, stackTrace) {
      _log('Patient profile retrieval failed: $e');
      _log('Stack trace: $stackTrace');
      rethrow;
    }
  }

  /// Checks required onboarding fields.
  bool isProfileComplete(Map<String, dynamic> profileData) {
    final age = profileData['age'];
    final firstDayOfPeriod =
    profileData['first_day_of_period'];
    final cycleLength = profileData['cycle_length'];
    final periodDuration = profileData['period_duration'];

    return age != null &&
        firstDayOfPeriod != null &&
        cycleLength != null &&
        periodDuration != null;
  }
}
