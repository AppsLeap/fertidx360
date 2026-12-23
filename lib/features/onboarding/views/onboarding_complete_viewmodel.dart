import 'package:flutter/foundation.dart';
import 'package:ferti_360/storage/base_viewmodel.dart';
import 'onboarding_api_service.dart';
import 'onboarding_data.dart';

enum SaveStatus { success, failure, ignored }

class OnboardingSaveResult {
  const OnboardingSaveResult.success()
      : status = SaveStatus.success,
        message = null;

  const OnboardingSaveResult.failure(String this.message)
      : status = SaveStatus.failure;

  /// Returned when a save is already running (double tap).
  const OnboardingSaveResult.ignored()
      : status = SaveStatus.ignored,
        message = null;

  final SaveStatus status;
  final String? message;
}

class OnboardingCompleteViewModel extends BaseViewModel {
  OnboardingCompleteViewModel({
    required this.data,
    OnboardingRepository? repository,
  }) : _repository = repository ?? OnboardingApiService();

  final OnboardingData data;
  final OnboardingRepository _repository;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  void _log(String message) {
    debugPrint('[OnboardingCompleteViewModel] $message');
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  /// Creates the patient on the backend (POST /patient, falling back to PUT
  /// when the patient already exists).
  Future<OnboardingSaveResult> completeOnboarding() async {
    if (_isLoading) return const OnboardingSaveResult.ignored();
    _setLoading(true);

    try {
      _log('Saving onboarding information.');
      await _repository.saveOnboardingProfile(data);
      _log('Onboarding information saved.');
      return const OnboardingSaveResult.success();
    } catch (e, stackTrace) {
      _log('Save failed: $e');
      _log('Stack trace: $stackTrace');
      final message = e is OnboardingException
          ? e.message
          : 'Error saving profile: $e';
      return OnboardingSaveResult.failure(message);
    } finally {
      _setLoading(false);
    }
  }
}
