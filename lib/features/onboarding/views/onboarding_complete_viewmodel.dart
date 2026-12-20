
import 'package:flutter/foundation.dart';
import 'package:ferti_360/features/auth/views/login_api_service.dart';

class OnboardingCompleteViewModel {
  void _log(String message) {
    debugPrint('[OnboardingCompleteViewModel] $message');
  }

  Future<void> saveOnboardingProfile({
    required int age,
    required DateTime firstDayOfPeriod,
    required int cycleLength,
    required int periodDuration,
    required List<String> selectedSymptoms,
    required Map<String, List<String>> categorizedSymptoms,
    required String otherIssues,
  }) async {
    try {
      _log('Saving onboarding information.');

      await LoginApiService.saveOnboardingProfile(
        age: age,
        firstDayOfPeriod: firstDayOfPeriod,
        cycleLength: cycleLength,
        periodDuration: periodDuration,
        selectedSymptoms: selectedSymptoms,
        categorizedSymptoms: categorizedSymptoms,
        otherIssues: otherIssues,
      );

      _log('Onboarding information saved.');
    } catch (e, stackTrace) {
      _log('Save failed: $e');
      _log('Stack trace: $stackTrace');
      rethrow;
    }
  }
}
