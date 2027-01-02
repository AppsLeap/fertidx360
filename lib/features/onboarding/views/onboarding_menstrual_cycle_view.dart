import 'package:flutter/material.dart';
import 'onboarding_complete_view.dart';
import 'onboarding_data.dart';
import 'onboarding_menstrual_cycle_viewmodel.dart';

class OnboardingMenstrualCycleView extends StatefulWidget {
  final OnboardingData draft;

  const OnboardingMenstrualCycleView({
    super.key,
    required this.draft,
  });

  @override
  State<OnboardingMenstrualCycleView> createState() =>
      _OnboardingMenstrualCycleViewState();
}

class _OnboardingMenstrualCycleViewState
    extends State<OnboardingMenstrualCycleView> {
  static const Color _teal = Color(0xFF5DADA4);

  late final OnboardingMenstrualCycleViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = OnboardingMenstrualCycleViewModel(draft: widget.draft);
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  void _handleNext() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => OnboardingCompleteView(data: _viewModel.buildDraft()),
      ),
    );
  }

  Widget _progressSegment() => Expanded(
    child: Container(
      height: 6,
      decoration: BoxDecoration(
        color: _teal,
        borderRadius: BorderRadius.circular(3),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F0),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 40),
              Center(
                child: Image.asset('assets/logo.png', width: 50, height: 50),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  _progressSegment(),
                  const SizedBox(width: 8),
                  _progressSegment(),
                  const SizedBox(width: 8),
                  _progressSegment(),
                  const SizedBox(width: 8),
                  _progressSegment(),
                ],
              ),
              const SizedBox(height: 36),
              const Text(
                'Menstrual Cycle Symptoms',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF2D2D2D),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Select the symptoms you commonly experience across your cycle phases.',
                style: TextStyle(fontSize: 14, color: Color(0xFF7A7A7A)),
              ),
              const SizedBox(height: 24),

              ListenableBuilder(
                listenable: _viewModel,
                builder: (context, _) {
                  return Column(
                    children: [
                      for (final category
                      in OnboardingMenstrualCycleViewModel.categories) ...[
                        _buildExpandableSection(category),
                        const SizedBox(height: 16),
                      ],
                    ],
                  );
                },
              ),

              const SizedBox(height: 8),
              const Text(
                'Other Issues / Notes',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF5A5A5A),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _viewModel.otherIssuesController,
                maxLines: 3,
                style: const TextStyle(fontSize: 16, color: Color(0xFF2D2D2D)),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: Colors.white,
                  hintText: 'Type any other specific issues or symptoms here...',
                  hintStyle: const TextStyle(color: Color(0xFFB0B0B0)),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.all(16),
                ),
              ),
              const SizedBox(height: 40),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text(
                      'Back',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF7A7A7A),
                      ),
                    ),
                  ),
                  ElevatedButton(
                    onPressed: _handleNext,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _teal,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 40,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 0,
                    ),
                    child: const Text(
                      'Next',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildExpandableSection(SymptomCategory category) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: ExpansionTile(
        title: Text(
          category.title,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Color(0xFF2D2D2D),
          ),
        ),
        iconColor: _teal,
        collapsedIconColor: const Color(0xFF7A7A7A),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: _buildChipGroup(category),
          ),
        ],
      ),
    );
  }

  Widget _buildChipGroup(SymptomCategory category) {
    return Wrap(
      spacing: 8.0,
      runSpacing: 8.0,
      children: category.symptoms.map((symptom) {
        final isSelected = _viewModel.isSelected(category.key, symptom);
        return FilterChip(
          label: Text(symptom),
          selected: isSelected,
          selectedColor: _teal.withValues(alpha: 0.5),
          checkmarkColor: _teal,
          backgroundColor: const Color(0xFFF5F5F0),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(
              color: isSelected ? _teal : Colors.transparent,
            ),
          ),
          labelStyle: TextStyle(
            color: isSelected ? const Color(0xFF2D2D2D) : const Color(0xFF5A5A5A),
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
          ),
          onSelected: (_) => _viewModel.toggleSymptom(category.key, symptom),
        );
      }).toList(),
    );
  }
}
