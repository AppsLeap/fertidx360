import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'user_identity.dart';
import 'package:ferti_360/storage/api_client.dart';
import 'package:ferti_360/storage/storage.dart';
import 'medication_viewmodel.dart';
import 'onboarding_data.dart';

/// Abstraction the view models depend on (Dependency Inversion).
abstract class OnboardingRepository {
  /// Creates (or updates, if the patient already exists) the patient profile
  /// using everything collected during onboarding.
  Future<void> saveOnboardingProfile(OnboardingData data);
}

class OnboardingException implements Exception {
  const OnboardingException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Signature of [ApiClient.createOrUpdatePatient]. POSTs first and falls back
/// to PUT on HTTP 409 (duplicate cognitoSub), so no second record is created.
typedef PatientWriter = Future<Map<String, dynamic>> Function({
required String idToken,
required Map<String, dynamic> patientData,
});

/// Builds the `POST /patient` body and sends it through [ApiClient].
/// All HTTP, header and error handling is reused from `api_client.dart`.
class OnboardingApiService implements OnboardingRepository {
  OnboardingApiService({
    PatientWriter? patientWriter,
    Future<String?> Function()? readIdToken,
    Future<String?> Function()? readRole,
    Future<String?> Function()? readEmail,
    Future<Map<String, dynamic>?> Function()? readProfile,
    Future<void> Function(Map<String, dynamic> profile)? cacheProfile,
  })  : _writePatient = patientWriter ?? ApiClient.createOrUpdatePatient,
        _readIdToken = readIdToken ?? Storage.getIdToken,
        _readRole = readRole ?? Storage.getRole,
        _readEmail = readEmail ?? Storage.getEmail,
        _readProfile = readProfile ?? Storage.getProfileData,
        _cacheProfile = cacheProfile ?? Storage.saveProfileData;

  final PatientWriter _writePatient;
  final Future<String?> Function() _readIdToken;
  final Future<String?> Function() _readRole;
  final Future<String?> Function() _readEmail;
  final Future<Map<String, dynamic>?> Function() _readProfile;
  final Future<void> Function(Map<String, dynamic> profile) _cacheProfile;

  /// Profile fields that are sent back on an update.
  static const _profileFields = [
    'age',
    'first_day_of_period',
    'onboarding_period_start',
    'cycle_length',
    'period_duration',
    'selected_symptoms',
    'categorized_symptoms',
    'other_issues',
    'medications',
    'daily_logs',
  ];

  void _log(String message) => debugPrint('[OnboardingApiService] $message');

  /// Debug builds only, because the body holds personal health data.
  /// Printed line by line so that Android does not cut off long output.
  void _logBody(String title, Object? body) {
    if (!kDebugMode) return;
    final text = JsonEncoder.withIndent('  ', (v) => v.toString()).convert(body);
    _log('$title:');
    for (final line in text.split('\n')) {
      debugPrint(line);
    }
  }

  @override
  Future<void> saveOnboardingProfile(OnboardingData data) async {
    if (!data.isComplete) {
      throw const OnboardingException(
        'Onboarding details are incomplete. Please go back and fill them in.',
      );
    }

    final session = await _readSession();
    final payload = buildPatientPayload(
      identity: session.identity,
      role: session.role,
      data: data,
    );

    _log('Creating patient profile.');
    await _writePatient(idToken: session.token, patientData: payload);
    _log('Patient profile saved.');

    await _tryCache(payload);
  }

  /// Applies [changes] to the cached profile, sends the whole profile to the
  /// server, and returns the updated copy. Throws if the server update fails.
  Future<Map<String, dynamic>> updatePatientProfile(
      Map<String, dynamic> changes,
      ) async {
    final stored = await _readProfile();
    if (stored == null) {
      throw const OnboardingException('No profile found. Please login again.');
    }
    final nested = stored['data'];
    final profile = <String, dynamic>{
      if (nested is Map) ...Map<String, dynamic>.from(nested),
      ...stored,
      ...changes,
    }..remove('data');

    final session = await _readSession();
    final payload = <String, dynamic>{
      'cognitoSub': session.identity.cognitoSub,
      'email': session.identity.email,
      'fullName': profile['fullName'] ?? session.identity.fullName,
      'role': session.role,
      'authProvider': session.identity.authProvider,
      for (final field in _profileFields)
        if (profile[field] != null) field: profile[field],
      // Sent even when null, so that the server can clear it.
      if (profile.containsKey('actual_period_date'))
        'actual_period_date': profile['actual_period_date'],
    };

    _logBody('Update patient request', payload);
    try {
      final response = await _writePatient(
          idToken: session.token, patientData: payload);
      _logBody('Update patient response', response);
    } catch (e) {
      _log('Update patient failed: $e');
      rethrow;
    }

    final updated = <String, dynamic>{...profile, ...payload};
    await _tryCache(updated);
    return updated;
  }

  Future<({String token, UserIdentity identity, String role})>
  _readSession() async {
    final token = await _readIdToken();
    if (token == null || token.isEmpty) {
      throw const OnboardingException(
        'ID token is unavailable. Please login again.',
      );
    }

    final claims = JwtClaims.decode(token);
    if (claims == null) {
      throw const OnboardingException('Unable to read user information.');
    }

    final identity = UserIdentity.fromClaims(
      claims,
      fallbackEmail: await _readEmail(),
    );
    if (identity == null) {
      throw const OnboardingException(
        'Required user information (id / email) is missing.',
      );
    }

    final role = await _readRole();
    if (role == null || role.isEmpty) {
      throw const OnboardingException('User role is unavailable.');
    }

    return (token: token, identity: identity, role: role);
  }

  // The server already has the data; a local cache failure must not make the
  // user think saving failed.
  Future<void> _tryCache(Map<String, dynamic> profile) async {
    try {
      await _cacheProfile(profile);
    } catch (e) {
      _log('Local profile cache failed: $e');
    }
  }

  /// Pure function so the payload shape can be unit-tested.
  @visibleForTesting
  static Map<String, dynamic> buildPatientPayload({
    required UserIdentity identity,
    required String role,
    required OnboardingData data,
  }) {
    return <String, dynamic>{
      'cognitoSub': identity.cognitoSub,
      'email': identity.email,
      'fullName': identity.fullName,
      'role': role,
      'authProvider': identity.authProvider,
      'age': data.age,
      'first_day_of_period': formatIsoDate(data.firstDayOfPeriod!),
      'cycle_length': data.cycleLength,
      'period_duration': data.periodDuration,
      'selected_symptoms': data.selectedSymptoms,
      'categorized_symptoms': data.categorizedSymptoms,
      'other_issues': data.otherIssues,
      'medications': data.medications.map((m) => m.toJson()).toList(),
    };
  }
}
