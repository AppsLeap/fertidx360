import 'package:flutter/material.dart';
import 'medication_view.dart';
import 'medication_viewmodel.dart';
import 'onboarding_age_viewmodel.dart';
import 'onboarding_cycle_info.dart';

class OnboardingAgeView extends StatefulWidget {
  const OnboardingAgeView({super.key});

  @override
  State<OnboardingAgeView> createState() => _OnboardingAgeViewState();
}

class _OnboardingAgeViewState extends State<OnboardingAgeView> {
  static const Color _teal = Color(0xFF5DADA4);

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final OnboardingAgeViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = OnboardingAgeViewModel();
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _openMedicationSetup() async {
    final result = await Navigator.push<List<MedicationSchedule>>(
      context,
      MaterialPageRoute(
        builder: (_) => MedicationView(initialMedications: _viewModel.medications),
      ),
    );
    if (result != null && mounted) _viewModel.setMedications(result);
  }

  void _handleNext() {
    if (!_formKey.currentState!.validate()) return;
    final draft = _viewModel.buildDraft();
    if (draft == null) return;

    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => OnboardingCycleInfo(draft: draft)),
    );
  }

  Widget _progressSegment(Color color, {int flex = 1}) => Expanded(
    flex: flex,
    child: Container(
      height: 6,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(3),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F0),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Form(
            key: _formKey,
            child: ListenableBuilder(
              listenable: _viewModel,
              builder: (context, _) {
                return Column(
                  children: [
                    const SizedBox(height: 60),
                    Image.asset('assets/logo.png', width: 50, height: 50),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        _progressSegment(_teal),
                        const SizedBox(width: 8),
                        _progressSegment(_teal),
                        const SizedBox(width: 8),
                        _progressSegment(const Color(0xFFD9D9D9), flex: 2),
                      ],
                    ),
                    const SizedBox(height: 40),
                    const Text(
                      "What's your age?",
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF2D2D2D),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'This helps in providing more accurate insights.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 14, color: Color(0xFF7A7A7A)),
                    ),
                    const SizedBox(height: 28),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Age',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF5A5A5A),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _viewModel.ageController,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(
                        fontSize: 16,
                        color: Color(0xFF2D2D2D),
                      ),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 16,
                        ),
                        hintText: '29',
                        hintStyle: const TextStyle(color: Color(0xFFB0B0B0)),
                      ),
                      validator: _viewModel.validateAge,
                    ),
                    const SizedBox(height: 20),

                    // Medication section placed immediately below the age field.
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Medication (optional)',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF5A5A5A),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    InkWell(
                      onTap: _openMedicationSetup,
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            const CircleAvatar(
                              backgroundColor: Color(0xFFE5F3F0),
                              child: Icon(Icons.medication_outlined, color: _teal),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _viewModel.medicationTitle,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF2D2D2D),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _viewModel.medicationSubtitle,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFF777777),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              _viewModel.hasMedications ? Icons.chevron_right : Icons.add,
                              color: _teal,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_viewModel.hasMedications) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          _viewModel.medicationNames,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: _teal),
                        ),
                      ),
                    ],
                    const Spacer(),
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
      ),
    );
  }
}
