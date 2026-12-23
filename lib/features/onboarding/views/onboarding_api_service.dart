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
    Future<void> Function(Map<String, dynamic> profile)? cacheProfile,
  })  : _writePatient = patientWriter ?? ApiClient.createOrUpdatePatient,
        _readIdToken = readIdToken ?? Storage.getIdToken,
        _readRole = readRole ?? Storage.getRole,
        _readEmail = readEmail ?? Storage.getEmail,
        _cacheProfile = cacheProfile ?? Storage.saveProfileData;

  final PatientWriter _writePatient;
  final Future<String?> Function() _readIdToken;
  final Future<String?> Function() _readRole;
  final Future<String?> Function() _readEmail;
  final Future<void> Function(Map<String, dynamic> profile) _cacheProfile;

  void _log(String message) => debugPrint('[OnboardingApiService] $message');

  @override
  Future<void> saveOnboardingProfile(OnboardingData data) async {
    if (!data.isComplete) {
      throw const OnboardingException(
        'Onboarding details are incomplete. Please go back and fill them in.',
      );
    }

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

    final payload = buildPatientPayload(
      identity: identity,
      role: role,
      data: data,
    );

    _log('Creating patient profile.');
    await _writePatient(idToken: token, patientData: payload);
    _log('Patient profile saved.');

    // The server already has the data; a local cache failure must not make the
    // user think onboarding failed.
    try {
      await _cacheProfile(payload);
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
