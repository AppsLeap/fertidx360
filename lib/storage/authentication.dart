
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:ferti_360/storage/storage.dart';

/// Handles Supabase authentication and profile retrieval.
class Authentication {
  Authentication._();

  static final SupabaseClient _supabase =
      Supabase.instance.client;

  /// Creates a new account or signs in an existing user.
  static Future<User?> authenticate({
    required String email,
    required String password,
    required String role,
  }) async {
    try {
      _log('Authentication started.');

      User? user;

      try {
        _log('Attempting signup.');

        final AuthResponse response =
        await _supabase.auth.signUp(
          email: email,
          password: password,
        );

        user = response.user;

        if (user != null) {
          _log('Signup returned a user.');

          await _createOrUpdateUserRecord(
            user: user,
            email: email,
            role: role,
          );
        }
      } on AuthException catch (signupError) {
        _log('Signup failed with AuthException.');

        // Attempt login for an existing account.
        _log('Attempting sign-in.');

        final AuthResponse signinResponse =
        await _supabase.auth.signInWithPassword(
          email: email,
          password: password,
        );

        user = signinResponse.user;

        if (user != null) {
          _log('Sign-in successful.');
        }
      }

      if (user == null) {
        _log('Authentication returned no user.');
        return null;
      }

      _log('Authentication completed.');

      return user;
    } catch (e, stackTrace) {
      _log('Authentication failed: $e');
      _log('Stack trace: $stackTrace');

      rethrow;
    }
  }

  /// Creates or updates the user's account record.
  static Future<void> _createOrUpdateUserRecord({
    required User user,
    required String email,
    required String role,
  }) async {
    try {
      _log('Upserting users table record.');

      await _supabase.from('users').upsert({
        'id': user.id,
        'email': email,
        'role': role,
      });

      _log('Users table upsert completed.');
    } catch (e, stackTrace) {
      _log('Users table upsert failed: $e');
      _log('Stack trace: $stackTrace');

      rethrow;
    }
  }

  /// Fetches the complete profile from Supabase and caches it.
  static Future<Map<String, dynamic>?> fetchAndCacheProfile() async {
    try {
      _log('Fetching complete profile.');

      final User? user = _supabase.auth.currentUser;

      if (user == null) {
        _log('No authenticated user available.');
        return null;
      }

      _log('Fetching users table.');

      final Map<String, dynamic>? userData =
      await _supabase
          .from('users')
          .select()
          .eq('id', user.id)
          .maybeSingle();

      _log('Fetching patient_profiles table.');

      final Map<String, dynamic>? patientData =
      await _supabase
          .from('patient_profiles')
          .select()
          .eq('user_id', user.id)
          .maybeSingle();

      final Map<String, dynamic> profileData = {
        'email': user.email ?? 'N/A',
        'auth_user_id': user.id,
        ...?userData,
        ...?patientData,
      };

      _log('Profile data combined.');

      // Delegate local storage to Storage.
      await Storage.saveProfileData(profileData);

      _log('Profile cached successfully.');

      return profileData;
    } catch (e, stackTrace) {
      _log('Profile fetch failed: $e');
      _log('Stack trace: $stackTrace');

      rethrow;
    }
  }

  /// Saves patient onboarding data to Supabase.
  static Future<void> saveOnboardingProfile({
    required int age,
    required DateTime firstDayOfPeriod,
    required int cycleLength,
    required int periodDuration,
    required List<String> selectedSymptoms,
    required Map<String, List<String>> categorizedSymptoms,
    required String otherIssues,
  }) async {
    _log('Onboarding profile save started.');

    try {
      final User? user = _supabase.auth.currentUser;

      if (user == null) {
        _log('Save failed: No authenticated user.');
        throw Exception('No active user session found.');
      }

      _log('Authenticated user verified.');

      final Map<String, dynamic> profileData = {
        'user_id': user.id,
        'age': age,
        'first_day_of_period':
        firstDayOfPeriod.toIso8601String().split('T')[0],
        'cycle_length': cycleLength,
        'period_duration': periodDuration,
        'selected_symptoms': selectedSymptoms,
        'categorized_symptoms': categorizedSymptoms,
        'other_issues': otherIssues,
      };

      _log('Sending onboarding data to patient_profiles.');

      await _supabase
          .from('patient_profiles')
          .upsert(profileData, onConflict: 'user_id');

      _log('Onboarding profile saved successfully.');
    } catch (e, stackTrace) {
      _log('Onboarding profile save failed: $e');
      _log('$stackTrace');
      rethrow;
    }
  }

  /// Checks whether the fetched profile contains onboarding data.
  static bool isProfileComplete(
      Map<String, dynamic> profileData,
      ) {
    final dynamic age = profileData['age'];
    final dynamic firstDayOfPeriod =
    profileData['first_day_of_period'];
    final dynamic cycleLength = profileData['cycle_length'];
    final dynamic periodDuration =
    profileData['period_duration'];

    final bool isComplete =
        age != null &&
            firstDayOfPeriod != null &&
            cycleLength != null &&
            periodDuration != null;

    _log('Profile completion check: $isComplete');

    return isComplete;
  }

  static void _log(String message) {
    print('[Authentication] $message');
  }
}
