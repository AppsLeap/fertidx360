import 'package:flutter/material.dart';
import 'package:ferti_360/core/constants/app_colors.dart';

class DailyLogModalView extends StatefulWidget {
  final DateTime selectedDate;

  /// What was saved for this date earlier, if anything.
  final Map<String, dynamic>? initialLog;

  /// Saves the log. Should throw if saving fails.
  final Future<void> Function(Map<String, dynamic> log) onSave;

  const DailyLogModalView({
    super.key,
    required this.selectedDate,
    required this.onSave,
    this.initialLog,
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

  final TextEditingController _sleepController = TextEditingController();
  final TextEditingController _weightController = TextEditingController();
  final TextEditingController _otherSymptomsController =
  TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    final log = widget.initialLog;
    if (log == null) return;
    _selectedPeriodFlow = log['period_flow']?.toString();
    _positiveOvulationTest = log['ovulation_test'] == true;
    _selectedSymptoms.addAll(
        (log['symptoms'] as List? ?? const []).map((s) => s.toString()));
    _selectedMood = log['mood']?.toString();
    _sleepController.text = log['sleep']?.toString() ?? '';
    _weightController.text = log['weight']?.toString() ?? '';
    _otherSymptomsController.text = log['other_symptoms']?.toString() ?? '';
  }

  String _formatDate(DateTime date) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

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
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected ? Colors.white : AppColors.textGrey,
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
            onTap: () => setState(() => toggle(option)),
          ),
      ],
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
    setState(() {
      _saving = true;
      _saveError = null;
    });

    try {
      await widget.onSave({
        'date': DateTime(
          widget.selectedDate.year,
          widget.selectedDate.month,
          widget.selectedDate.day,
        ),
        'period_flow': _selectedPeriodFlow,
        'ovulation_test': _positiveOvulationTest,
        'symptoms': _selectedSymptoms.toList(),
        'other_symptoms': _otherSymptomsController.text.trim(),
        'mood': _selectedMood,
        'sleep': _sleepController.text.trim(),
        'weight': _weightController.text.trim(),
      });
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
                      maxLines: 2,
                      decoration: _fieldDecoration(
                          label: 'Other Symptoms / Notes'),
                    ),
                    const SizedBox(height: 24),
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
                            'Sleep (hours)', _sleepController, '8'),
                        const SizedBox(width: 16),
                        _buildNumberField(
                            'Weight (lbs)', _weightController, '140'),
                      ],
                    ),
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
                            onPressed: _saving ? null : _handleSave,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryTeal,
                              foregroundColor: Colors.white,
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
