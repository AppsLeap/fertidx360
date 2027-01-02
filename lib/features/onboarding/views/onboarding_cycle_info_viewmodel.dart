import 'package:flutter/material.dart';
import 'package:ferti_360/storage/error_rectifier.dart';
import 'package:ferti_360/storage/base_viewmodel.dart';
import 'onboarding_data.dart';

class OnboardingCycleInfoViewModel extends BaseViewModel {
  OnboardingCycleInfoViewModel({
    required this.draft,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    errors.addListener(notifyListeners);
  }

  static const int minCycleLength = 21;
  static const int maxCycleLength = 35;
  static const int minPeriodDuration = 1;
  static const int maxPeriodDuration = 15;

  final OnboardingData draft;
  final DateTime Function() _clock;

  final ErrorRectifier errors = ErrorRectifier();
  final TextEditingController cycleLengthController = TextEditingController();
  final TextEditingController periodLengthController = TextEditingController();

  DateTime? _selectedDate;
  DateTime? get selectedDate => _selectedDate;
  bool get hasDate => _selectedDate != null;

  DateTime get firstSelectableDate => DateTime(2020);

  DateTime get lastSelectableDate {
    final now = _clock();
    return DateTime(now.year, now.month, now.day);
  }

  /// Placeholder shown until a date is picked.
  String get dateText {
    final date = _selectedDate;
    if (date == null) return '';
    return '${date.day.toString().padLeft(2, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-${date.year}';
  }

  void selectDate(DateTime date) {
    errors.clear('date');
    if (date == _selectedDate) return;
    _selectedDate = DateTime(date.year, date.month, date.day);
    notifyListeners();
  }

  // ----- Validation -----

  String? validateCycleLength(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Please enter cycle length';
    final days = int.tryParse(text);
    if (days == null) return 'Please enter a valid number';
    if (days < minCycleLength || days > maxCycleLength) {
      return 'Cycle length should be between $minCycleLength and '
          '$maxCycleLength days';
    }
    return null;
  }

  String? validatePeriodDuration(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Please enter period duration';
    final days = int.tryParse(text);
    if (days == null) return 'Please enter a valid number';
    if (days < minPeriodDuration || days > maxPeriodDuration) {
      return 'Please enter valid days ($minPeriodDuration - '
          '$maxPeriodDuration)';
    }
    return null;
  }

  /// Message for the date field, or null when the date is valid.
  String? get dateError {
    final date = _selectedDate;
    if (date == null) {
      return 'Please select the first day of your last period';
    }
    if (date.isAfter(lastSelectableDate)) {
      return 'The first day of your last period cannot be in the future';
    }
    return null;
  }

  /// Returns null and records the errors when any field is invalid.
  OnboardingData? buildDraft() {
    final valid = errors.validate({
      'date': dateError,
      'cycle': validateCycleLength(cycleLengthController.text),
      'period': validatePeriodDuration(periodLengthController.text),
    });
    if (!valid) return null;
    return draft.copyWith(
      firstDayOfPeriod: _selectedDate,
      cycleLength: int.parse(cycleLengthController.text.trim()),
      periodDuration: int.parse(periodLengthController.text.trim()),
    );
  }

  @override
  void dispose() {
    errors.dispose();
    cycleLengthController.dispose();
    periodLengthController.dispose();
    super.dispose();
  }
}
