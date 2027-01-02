import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:ferti_360/core/constants/app_colors.dart';

// Adjust these three paths to where the files live in your project.
import 'package:ferti_360/features/onboarding/views/medication_view.dart';
import 'package:ferti_360/features/onboarding/views/medication_viewmodel.dart';
import 'package:ferti_360/features/onboarding/views/onboarding_menstrual_cycle_viewmodel.dart';

class DailyLogModalView extends StatefulWidget {
  final DateTime selectedDate;

  /// What was saved for this date earlier, if anything.
  final Map<String, dynamic>? initialLog;

  /// The patient's current medications. These belong to the patient, not to
  /// one date.
  final List<MedicationSchedule> initialMedications;

  /// The patient's current `categorized_symptoms`, keyed by
  /// [SymptomCategory.key]. These also belong to the patient.
  final Map<String, dynamic> initialCategorizedSymptoms;

  /// `actual_period_date` from the saved patient details, if any.
  final DateTime? savedActualPeriodDate;

  /// Shown when there is no saved actual date. It is never saved by itself.
  final DateTime? predictedPeriodDate;

  /// Saves the daily log. Should throw if saving fails.
  final Future<void> Function(Map<String, dynamic> log) onSave;

  /// Calls the update patient API with only the fields that changed.
  /// Should throw if saving fails.
  final Future<void> Function(Map<String, dynamic> changes) onUpdatePatient;

  const DailyLogModalView({
    super.key,
    required this.selectedDate,
    required this.onSave,
    required this.onUpdatePatient,
    this.initialLog,
    this.savedActualPeriodDate,
    this.predictedPeriodDate,
    this.initialMedications = const [],
    this.initialCategorizedSymptoms = const {},
  });

  @override
  State<DailyLogModalView> createState() => _DailyLogModalViewState();
}

class _DailyLogModalViewState extends State<DailyLogModalView> {
  String? _selectedPeriodFlow;
  bool _positiveOvulationTest = false;
  final Set<String> _selectedSymptoms = {};
  String? _selectedMood;
  bool _saving = false;
  String? _saveError;

  List<MedicationSchedule> _medications = [];
  DateTime? _actualPeriodDate;
  DateTime? _savedPeriodDate;
  final Map<String, Set<String>> _phaseSymptoms = {};

  // Snapshots of what is already saved, used to detect real changes.
  late String _savedLog;
  late String _savedMedications;
  late String _savedPhaseSymptoms;

  final TextEditingController _sleepController = TextEditingController();
  final TextEditingController _weightController = TextEditingController();
  final TextEditingController _otherSymptomsController =
  TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();

    final log = widget.initialLog;
    if (log != null) {
      _selectedPeriodFlow = log['period_flow']?.toString();
      _positiveOvulationTest = log['ovulation_test'] == true;
      _selectedSymptoms.addAll(
          (log['symptoms'] as List? ?? const []).map((s) => s.toString()));
      _selectedMood = log['mood']?.toString();
      _sleepController.text = log['sleep']?.toString() ?? '';
      _weightController.text = log['weight']?.toString() ?? '';
      _otherSymptomsController.text = log['other_symptoms']?.toString() ?? '';
    }

    _medications = widget.initialMedications.map((m) => m.copy()).toList();
    for (final category in OnboardingMenstrualCycleViewModel.categories) {
      final saved =
          widget.initialCategorizedSymptoms[category.key] as List? ?? const [];
      _phaseSymptoms[category.key] = saved.map((s) => s.toString()).toSet();
    }

    _actualPeriodDate = widget.savedActualPeriodDate;
    _savedPeriodDate = widget.savedActualPeriodDate;

    _savedLog = _logSnapshot(_buildLog());
    _savedMedications = jsonEncode(_medicationsJson());
    _savedPhaseSymptoms = jsonEncode(_phaseSymptomsJson());

    // Typing must also re-check whether Save should be enabled.
    _sleepController.addListener(_refresh);
    _weightController.addListener(_refresh);
    _otherSymptomsController.addListener(_refresh);
  }

  void _refresh() => setState(() {});

  // Lists are sorted so that un-ticking and re-ticking a chip is not a change.
  Map<String, dynamic> _buildLog() => {
    'period_flow': _selectedPeriodFlow,
    'ovulation_test': _positiveOvulationTest,
    'symptoms': _selectedSymptoms.toList()..sort(),
    'other_symptoms': _otherSymptomsController.text.trim(),
    'mood': _selectedMood,
    'sleep': _sleepController.text.trim(),
    'weight': _weightController.text.trim(),
  };

  // Compares numbers by value, so "65", "65." and "65.0" are the same.
  String _logSnapshot(Map<String, dynamic> log) {
    String number(dynamic value) =>
        double.tryParse('$value')?.toString() ?? '$value';
    return jsonEncode({
      ...log,
      'sleep': number(log['sleep']),
      'weight': number(log['weight']),
    });
  }

  List<Map<String, dynamic>> _medicationsJson() =>
      _medications.map((m) => m.toJson()).toList();

  Map<String, List<String>> _phaseSymptomsJson() => {
    for (final entry in _phaseSymptoms.entries)
      entry.key: entry.value.toList()..sort(),
  };

  bool get _logChanged => _logSnapshot(_buildLog()) != _savedLog;
  bool get _periodDateChanged => _actualPeriodDate != _savedPeriodDate;
  bool get _medicationsChanged =>
      jsonEncode(_medicationsJson()) != _savedMedications;
  bool get _phaseSymptomsChanged =>
      jsonEncode(_phaseSymptomsJson()) != _savedPhaseSymptoms;
  bool get _hasChanges =>
      _logChanged ||
          _periodDateChanged ||
          _medicationsChanged ||
          _phaseSymptomsChanged;

  Future<void> _openMedications() async {
    FocusScope.of(context).unfocus();
    final result = await Navigator.push<List<MedicationSchedule>>(
      context,
      MaterialPageRoute(
        builder: (_) => MedicationView(initialMedications: _medications),
      ),
    );
    // Null means the user went back without tapping Save Medication Details.
    if (result == null || !mounted) return;
    setState(() => _medications = result);
  }

  Future<void> _pickActualPeriodDate() async {
    FocusScope.of(context).unfocus();
    final first = DateTime(2000);
    final today = DateUtils.dateOnly(DateTime.now());
    var initial = _actualPeriodDate ?? widget.predictedPeriodDate ?? today;
    // An actual date cannot be in the future.
    if (initial.isAfter(today)) initial = today;
    if (initial.isBefore(first)) initial = first;

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: today,
    );
    if (picked == null || !mounted) return;
    setState(() => _actualPeriodDate = picked);
  }

  Widget _buildPeriodDateField() {
    final shown = _actualPeriodDate ?? widget.predictedPeriodDate;
    return TextFormField(
      // A new key makes the field show the newly picked date.
      key: ValueKey(shown),
      initialValue: shown == null ? '' : _formatDate(shown),
      readOnly: true,
      enabled: !_saving,
      onTap: _pickActualPeriodDate,
      decoration: _fieldDecoration(hint: 'Select date').copyWith(
        helperText: _actualPeriodDate == null && shown != null
            ? 'Predicted date. Tap to enter the actual date.'
            : null,
        suffixIcon: _periodDateChanged
            ? IconButton(
          tooltip: 'Undo date change',
          icon: const Icon(Icons.undo),
          onPressed: _saving
              ? null
              : () => setState(
                  () => _actualPeriodDate = _savedPeriodDate),
        )
            : const Icon(Icons.calendar_today_outlined),
      ),
    );
  }

  String _formatDate(DateTime date) =>
      '${monthName(date.month)} ${date.day}, ${date.year}';

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: AppColors.textDark,
        ),
      ),
    );
  }

  // Selected: filled teal with a tick. Unselected: white with a grey outline.
  Widget _buildChipButton({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Semantics(
      button: true,
      selected: isSelected,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primaryTeal : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected
                  ? AppColors.primaryTeal
                  : const Color(0xFFD0D0D0),
              width: 1.5,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isSelected) ...[
                const Icon(Icons.check, size: 16, color: Colors.white),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight:
                    isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected ? Colors.white : AppColors.textGrey,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildChips(
      List<String> options,
      bool Function(String) isSelected,
      void Function(String) toggle,
      ) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final option in options)
          _buildChipButton(
            label: option,
            isSelected: isSelected(option),
            onTap: () {
              if (_saving) return;
              setState(() => toggle(option));
            },
          ),
      ],
    );
  }

  Widget _buildPhaseSection(SymptomCategory category) {
    final selected = _phaseSymptoms[category.key]!;
    // The onboarding titles are numbered ("1. ..."); drop the number here.
    final title = category.title.replaceFirst(RegExp(r'^\d+\.\s*'), '');

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: const Color(0xFFF7F7F7),
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: ExpansionTile(
          shape: const Border(),
          collapsedShape: const Border(),
          iconColor: AppColors.primaryTeal,
          title: Text(
            title,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: AppColors.textDark,
            ),
          ),
          subtitle: selected.isEmpty
              ? null
              : Text('${selected.length} selected',
              style: const TextStyle(color: AppColors.textGrey)),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          expandedAlignment: Alignment.centerLeft,
          children: [
            _buildChips(category.symptoms, selected.contains, (v) {
              if (!selected.remove(v)) selected.add(v);
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildMedicationTile() {
    return Material(
      color: const Color(0xFFF7F7F7),
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: const Icon(Icons.medication_outlined,
            color: AppColors.primaryTeal),
        title: const Text('Medication details'),
        subtitle: Text(
          _medications.isEmpty
              ? 'Add a medication'
              : _medications.map((m) => '${m.name} (${m.dosage})').join(', '),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: _saving ? null : _openMedications,
      ),
    );
  }

  InputDecoration _fieldDecoration({String? hint, String? label}) {
    return InputDecoration(
      hintText: hint,
      labelText: label,
      hintStyle: const TextStyle(color: Color(0xFFB0B0B0), fontSize: 14),
      labelStyle: const TextStyle(color: AppColors.textGrey),
      filled: true,
      fillColor: const Color(0xFFF0F0F0),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      contentPadding:
      const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    );
  }

  Widget _buildNumberField(
      String title, TextEditingController controller, String hint) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionTitle(title),
          SizedBox(
            width: 100,
            child: TextField(
              controller: controller,
              enabled: !_saving,
              keyboardType:
              const TextInputType.numberWithOptions(decimal: true),
              textAlign: TextAlign.center,
              decoration: _fieldDecoration(hint: hint),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleSave() async {
    // Capture everything before the first await.
    final log = _buildLog();
    final medications = _medicationsJson();
    final phaseSymptoms = _phaseSymptomsJson();
    final logChanged = _logChanged;
    final periodDate = _actualPeriodDate;
    final periodDateChanged = _periodDateChanged;
    final medicationsChanged = _medicationsChanged;
    final phaseSymptomsChanged = _phaseSymptomsChanged;

    setState(() {
      _saving = true;
      _saveError = null;
    });

    try {
      if (periodDateChanged ||
          medicationsChanged ||
          phaseSymptomsChanged) {
        await widget.onUpdatePatient({
          if (periodDateChanged && periodDate != null)
            'actual_period_date': formatIsoDate(periodDate),
          if (medicationsChanged) 'medications': medications,
          if (phaseSymptomsChanged) ...{
            'categorized_symptoms': phaseSymptoms,
            // Flat list kept for backwards compatibility, as in onboarding.
            'selected_symptoms':
            phaseSymptoms.values.expand((s) => s).toSet().toList(),
          },
        });
        // If the daily log fails below, a retry won't resend these.
        _savedPeriodDate = periodDate;
        _savedMedications = jsonEncode(medications);
        _savedPhaseSymptoms = jsonEncode(phaseSymptoms);
      }

      if (logChanged) {
        await widget.onSave({
          'date': DateTime(
            widget.selectedDate.year,
            widget.selectedDate.month,
            widget.selectedDate.day,
          ),
          ...log,
        });
        _savedLog = _logSnapshot(log);
      }

      if (mounted) Navigator.pop(context);
    } catch (e) {
      debugPrint('[DailyLogModalView] Save failed: $e');
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveError = 'Could not save. Check your connection and try again.';
      });
    }
  }

  @override
  void dispose() {
    _sleepController.dispose();
    _weightController.dispose();
    _otherSymptomsController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const symptoms = [
      'Cramps', 'Headache', 'Fatigue', 'Bloating', 'Nausea',
      'Tender Breasts', 'Acne', 'Backache', 'Mood Swings', 'Dizziness',
      'Insomnia',
    ];
    const moods = ['Happy', 'Calm', 'Anxious', 'Moody', 'Sad', 'Energetic'];
    final buttonShape =
    RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));

    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Log for ${_formatDate(widget.selectedDate)}',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textDark,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          Expanded(
            child: Scrollbar(
              controller: _scrollController,
              child: SingleChildScrollView(
                controller: _scrollController,
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSectionTitle('Actual Period Date'),
                    _buildPeriodDateField(),
                    const SizedBox(height: 24),
                    _buildSectionTitle('Period Flow'),
                    // Tap a selected option again to clear it.
                    _buildChips(
                      const ['Spotting', 'Light', 'Medium', 'Heavy'],
                          (v) => _selectedPeriodFlow == v,
                          (v) => _selectedPeriodFlow =
                      _selectedPeriodFlow == v ? null : v,
                    ),
                    const SizedBox(height: 24),
                    _buildSectionTitle('Ovulation Test'),
                    _buildChips(
                      const ['Positive Test'],
                          (_) => _positiveOvulationTest,
                          (_) => _positiveOvulationTest = !_positiveOvulationTest,
                    ),
                    const SizedBox(height: 24),
                    _buildSectionTitle('Symptoms'),
                    _buildChips(
                      symptoms,
                      _selectedSymptoms.contains,
                          (v) {
                        if (!_selectedSymptoms.remove(v)) {
                          _selectedSymptoms.add(v);
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _otherSymptomsController,
                      enabled: !_saving,
                      maxLines: 2,
                      decoration: _fieldDecoration(
                          label: 'Other Symptoms / Notes'),
                    ),
                    const SizedBox(height: 24),
                    _buildSectionTitle('Usual Cycle Symptoms'),
                    for (final category
                    in OnboardingMenstrualCycleViewModel.categories)
                      _buildPhaseSection(category),
                    const SizedBox(height: 12),
                    _buildSectionTitle('Mood'),
                    _buildChips(
                      moods,
                          (v) => _selectedMood == v,
                          (v) => _selectedMood = _selectedMood == v ? null : v,
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        _buildNumberField(
                            'Sleep (hours)', _sleepController, 'e.g. 8'),
                        const SizedBox(width: 16),
                        _buildNumberField(
                            'Weight (lbs)', _weightController, 'e.g. 140'),
                      ],
                    ),
                    const SizedBox(height: 24),
                    _buildSectionTitle('Medications'),
                    _buildMedicationTile(),
                    const SizedBox(height: 32),
                    if (_saveError != null) ...[
                      Text(_saveError!,
                          style: const TextStyle(color: Colors.red)),
                      const SizedBox(height: 12),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _saving
                                ? null
                                : () => Navigator.pop(context),
                            style: OutlinedButton.styleFrom(
                              padding:
                              const EdgeInsets.symmetric(vertical: 16),
                              shape: buttonShape,
                            ),
                            child: const Text('Cancel'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            // A null callback disables the button.
                            onPressed:
                            _saving || !_hasChanges ? null : _handleSave,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryTeal,
                              foregroundColor: Colors.white,
                              disabledBackgroundColor: const Color(0xFFE0E0E0),
                              disabledForegroundColor: const Color(0xFF9E9E9E),
                              padding:
                              const EdgeInsets.symmetric(vertical: 16),
                              shape: buttonShape,
                              elevation: 0,
                            ),
                            child: Text(_saving ? 'Saving…' : 'Save'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}