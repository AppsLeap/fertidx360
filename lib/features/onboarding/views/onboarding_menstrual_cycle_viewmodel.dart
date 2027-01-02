import 'package:flutter/material.dart';
import 'package:ferti_360/storage/base_viewmodel.dart';
import 'onboarding_data.dart';

class SymptomCategory {
  const SymptomCategory({
    required this.key,
    required this.title,
    required this.symptoms,
  });

  /// Key sent to the backend inside `categorized_symptoms`.
  final String key;

  /// Heading shown in the UI.
  final String title;

  final List<String> symptoms;
}

class OnboardingMenstrualCycleViewModel extends BaseViewModel {
  OnboardingMenstrualCycleViewModel({required this.draft}) {
    for (final category in categories) {
      _selected[category.key] = <String>{};
    }
  }

  static const List<SymptomCategory> categories = [
    SymptomCategory(
      key: 'Pre-Menstrual',
      title: '1. Pre-Menstrual Symptoms',
      symptoms: [
        'Abdominal pain',
        'Lower abdomen cramps',
        'Lower back pain',
        'Breast tenderness',
        'Mood swings',
        'Irritability',
        'Headache',
        'Fatigue',
        'Bloating',
        'Pimples/acne',
        'Sleep changes',
        'Food cravings',
        'Anxiety',
      ],
    ),
    SymptomCategory(
      key: 'During Menstruation',
      title: '2. During Menstruation',
      symptoms: [
        'Period cramps',
        'Heavy menstrual bleeding',
        'Light bleeding/spotting',
        'Back pain',
        'Leg pain',
        'Headache',
        'Nausea',
        'Diarrhea',
        'Constipation',
        'Dizziness',
        'Weakness',
        'Fatigue',
        'Bloating',
        'Difficulty concentrating',
        'Sleep disturbance',
      ],
    ),
    SymptomCategory(
      key: 'Post-Menstrual',
      title: '3. Post-Menstrual Symptoms',
      symptoms: [
        'Mild abdominal discomfort',
        'Fatigue',
        'Weakness due to blood loss',
        'Headache',
        'Mood changes',
        'Low energy levels',
      ],
    ),
  ];

  final OnboardingData draft;

  final TextEditingController otherIssuesController = TextEditingController();

  final Map<String, Set<String>> _selected = {};

  bool isSelected(String categoryKey, String symptom) =>
      _selected[categoryKey]?.contains(symptom) ?? false;

  void toggleSymptom(String categoryKey, String symptom) {
    final set = _selected[categoryKey];
    if (set == null) return; // unknown category
    if (!set.remove(symptom)) set.add(symptom);
    notifyListeners();
  }

  Map<String, List<String>> get categorizedSymptoms => {
    for (final category in categories)
      category.key: _selected[category.key]!.toList(),
  };

  /// Flat, de-duplicated list (e.g. "Headache" picked in two phases appears
  /// once) kept for backwards compatibility with `selected_symptoms`.
  List<String> get allSelectedSymptoms =>
      <String>{for (final set in _selected.values) ...set}.toList();

  OnboardingData buildDraft() {
    return draft.copyWith(
      selectedSymptoms: allSelectedSymptoms,
      categorizedSymptoms: categorizedSymptoms,
      otherIssues: otherIssuesController.text.trim(),
    );
  }

  @override
  void dispose() {
    otherIssuesController.dispose();
    super.dispose();
  }
}
