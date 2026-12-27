import 'package:flutter/material.dart';
import 'onboarding_cycle_info_viewmodel.dart';
import 'onboarding_data.dart';
import 'onboarding_menstrual_cycle_view.dart';

class OnboardingCycleInfo extends StatefulWidget {
  final OnboardingData draft;

  const OnboardingCycleInfo({
    super.key,
    required this.draft,
  });

  @override
  State<OnboardingCycleInfo> createState() => _OnboardingCycleInfoState();
}

class _OnboardingCycleInfoState extends State<OnboardingCycleInfo> {
  static const Color _teal = Color(0xFF5DADA4);

  late final OnboardingCycleInfoViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = OnboardingCycleInfoViewModel(draft: widget.draft);
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _selectDate() async {
    _viewModel.errors.clear('date');
    final picked = await showDatePicker(
      context: context,
      initialDate: _viewModel.selectedDate ?? _viewModel.lastSelectableDate,
      firstDate: _viewModel.firstSelectableDate,
      lastDate: _viewModel.lastSelectableDate,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: _teal,
              onPrimary: Colors.white,
              onSurface: Color(0xFF2D2D2D),
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null && mounted) _viewModel.selectDate(picked);
  }

  void _handleNext() {
    final draft = _viewModel.buildDraft();
    if (draft == null) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => OnboardingMenstrualCycleView(draft: draft),
      ),
    );
  }

  Widget _progressSegment(Color color) => Expanded(
    child: Container(
      height: 6,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(3),
      ),
    ),
  );

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Align(
      alignment: Alignment.centerLeft,
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w500,
          color: Color(0xFF5A5A5A),
        ),
      ),
    ),
  );

  Widget _numberField(
      String id,
      TextEditingController controller,
      String hint,
      ) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      onTap: () => _viewModel.errors.clear(id),
      onChanged: (_) => _viewModel.errors.clear(id),
      style: const TextStyle(fontSize: 16, color: Color(0xFF2D2D2D)),
      decoration: InputDecoration(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        contentPadding:
        const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        hintText: hint,
        hintStyle: const TextStyle(color: Color(0xFFB0B0B0)),
        errorText: _viewModel.errors.fieldError(id),
        errorMaxLines: 2,
      ),
    );
  }

  Widget _dateBox() {
    final error = _viewModel.errors.fieldError('date');
    return InkWell(
      onTap: _selectDate,
      child: InputDecorator(
        decoration: InputDecoration(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
          contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          errorText: error,
          errorMaxLines: 2,
          suffixIcon: const Icon(
            Icons.calendar_today,
            size: 20,
            color: Color(0xFF7A7A7A),
          ),
        ),
        child: Text(
          _viewModel.dateText,
          style: const TextStyle(fontSize: 16, color: Color(0xFF2D2D2D)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F0),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: ListenableBuilder(
            listenable: _viewModel,
            builder: (context, _) {
              return Column(
                children: [
                  const SizedBox(height: 40),
                  Image.asset('assets/logo.png', width: 50, height: 50),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      _progressSegment(_teal),
                      const SizedBox(width: 8),
                      _progressSegment(_teal),
                      const SizedBox(width: 8),
                      _progressSegment(_teal),
                      const SizedBox(width: 8),
                      _progressSegment(const Color(0xFFD9D9D9)),
                    ],
                  ),
                  const SizedBox(height: 36),
                  const Text(
                    'Tell us about your cycle',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF2D2D2D),
                    ),
                  ),
                  const SizedBox(height: 30),
                  _label('First day of your last period'),
                  _dateBox(),
                  const SizedBox(height: 20),
                  _label('Average cycle length (days)'),
                  _numberField(
                      'cycle', _viewModel.cycleLengthController, '28'),
                  const SizedBox(height: 20),
                  _label('Average period duration (days)'),
                  _numberField('period', _viewModel.periodLengthController,
                      'e.g. 3, 5, or 8 (1 to 15 days)'),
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
              );
            },
          ),
        ),
      ),
    );
  }
}
