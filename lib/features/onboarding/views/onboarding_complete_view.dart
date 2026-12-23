import 'package:flutter/material.dart';
import 'package:ferti_360/features/appointments/views/main_scaffold.dart';
import 'onboarding_complete_viewmodel.dart';
import 'onboarding_data.dart';

class OnboardingCompleteView extends StatefulWidget {
  final OnboardingData data;

  const OnboardingCompleteView({
    super.key,
    required this.data,
  });

  @override
  State<OnboardingCompleteView> createState() =>
      _OnboardingCompleteViewState();
}

class _OnboardingCompleteViewState extends State<OnboardingCompleteView> {
  late final OnboardingCompleteViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = OnboardingCompleteViewModel(data: widget.data);
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _handleStartJourney() async {
    final result = await _viewModel.completeOnboarding();
    if (!mounted) return;

    switch (result.status) {
      case SaveStatus.success:
        final data = widget.data;
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(
            builder: (_) => MainScaffold(
              age: data.age!,
              firstDayOfPeriod: data.firstDayOfPeriod!,
              cycleLength: data.cycleLength!,
              selectedSymptoms: data.selectedSymptoms,
              categorizedSymptoms: data.categorizedSymptoms,
              otherIssues: data.otherIssues,
            ),
          ),
              (route) => false,
        );
        break;
      case SaveStatus.failure:
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result.message ?? 'Error saving profile.'),
            backgroundColor: Colors.red,
          ),
        );
        break;
      case SaveStatus.ignored:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F0),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Column(
            children: [
              const SizedBox(height: 60),
              Image.asset('assets/logo.png', width: 50, height: 50),
              const SizedBox(height: 24),
              Container(
                height: 6,
                decoration: BoxDecoration(
                  color: const Color(0xFF5DADA4),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const Spacer(flex: 2),
              Container(
                width: 80,
                height: 80,
                decoration: const BoxDecoration(
                  color: Color(0xFF5DADA4),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check, color: Colors.white, size: 48),
              ),
              const SizedBox(height: 40),
              const Text(
                'You\'re all set!',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF2D2D2D),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Your personalized fertility dashboard is\nready for you.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  color: Color(0xFF7A7A7A),
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 48),
              ListenableBuilder(
                listenable: _viewModel,
                builder: (context, _) {
                  final isLoading = _viewModel.isLoading;
                  return SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: isLoading ? null : _handleStartJourney,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFE878B4),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 0,
                      ),
                      child: isLoading
                          ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                          : const Text(
                        'Start My Journey',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  );
                },
              ),
              const Spacer(flex: 3),
            ],
          ),
        ),
      ),
    );
  }
}
