import 'package:flutter/material.dart';
import 'package:ferti_360/storage/error_rectifier.dart';
import 'package:ferti_360/storage/base_viewmodel.dart';
import 'medication_viewmodel.dart';
import 'onboarding_data.dart';

class OnboardingAgeViewModel extends BaseViewModel {
  OnboardingAgeViewModel() {
    // Screens listening to this viewmodel also rebuild on error changes.
    errors.addListener(notifyListeners);
  }

  static const int minAge = 18;
  static const int maxAge = 60;

  final ErrorRectifier errors = ErrorRectifier();
  final TextEditingController ageController = TextEditingController();

  List<MedicationSchedule> _medications = [];

  List<MedicationSchedule> get medications =>
      List.unmodifiable(_medications);

  bool get hasMedications => _medications.isNotEmpty;

  String get medicationTitle => _medications.isEmpty
      ? 'Add medication details'
      : '${_medications.length} medication'
      '${_medications.length == 1 ? '' : 's'} added';

  String get medicationSubtitle => _medications.isEmpty
      ? 'Set dosage, frequency and reminders'
      : 'Tap to review or update schedules';

  String get medicationNames => _medications.map((m) => m.name).join(', ');

  void setMedications(List<MedicationSchedule> value) {
    _medications = List<MedicationSchedule>.from(value);
    notifyListeners();
  }

  String? validateAge(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Please enter your age';
    final age = int.tryParse(text);
    if (age == null) return 'Please enter a valid number';
    if (age < minAge || age > maxAge) {
      return 'Age must be between $minAge and $maxAge';
    }
    return null;
  }

  /// Returns null and records the error when the age is invalid.
  OnboardingData? buildDraft() {
    if (!errors.validate({'age': validateAge(ageController.text)})) {
      return null;
    }
    return OnboardingData(
      age: int.parse(ageController.text.trim()),
      medications: List<MedicationSchedule>.from(_medications),
    );
  }

  @override
  void dispose() {
    errors.dispose();
    ageController.dispose();
    super.dispose();
  }
}
