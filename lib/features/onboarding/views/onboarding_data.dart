import 'medication_viewmodel.dart';

/// Immutable draft of everything collected during onboarding.
/// Each step returns a new copy via [copyWith] and passes it to the next step.
class OnboardingData {
  const OnboardingData({
    this.age,
    this.firstDayOfPeriod,
    this.cycleLength,
    this.periodDuration,
    this.selectedSymptoms = const [],
    this.categorizedSymptoms = const {},
    this.otherIssues = '',
    this.medications = const [],
  });

  final int? age;
  final DateTime? firstDayOfPeriod;
  final int? cycleLength;
  final int? periodDuration;
  final List<String> selectedSymptoms;
  final Map<String, List<String>> categorizedSymptoms;
  final String otherIssues;
  final List<MedicationSchedule> medications;

  /// All mandatory fields (the ones the backend requires) are present.
  bool get isComplete =>
      age != null &&
          firstDayOfPeriod != null &&
          cycleLength != null &&
          periodDuration != null;

  OnboardingData copyWith({
    int? age,
    DateTime? firstDayOfPeriod,
    int? cycleLength,
    int? periodDuration,
    List<String>? selectedSymptoms,
    Map<String, List<String>>? categorizedSymptoms,
    String? otherIssues,
    List<MedicationSchedule>? medications,
  }) {
    return OnboardingData(
      age: age ?? this.age,
      firstDayOfPeriod: firstDayOfPeriod ?? this.firstDayOfPeriod,
      cycleLength: cycleLength ?? this.cycleLength,
      periodDuration: periodDuration ?? this.periodDuration,
      selectedSymptoms: selectedSymptoms ?? this.selectedSymptoms,
      categorizedSymptoms: categorizedSymptoms ?? this.categorizedSymptoms,
      otherIssues: otherIssues ?? this.otherIssues,
      medications: medications ?? this.medications,
    );
  }
}
