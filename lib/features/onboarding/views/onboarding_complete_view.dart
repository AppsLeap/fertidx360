import 'package:flutter/material.dart';
import 'package:ferti_360/storage/authentication.dart';
import 'package:ferti_360/features/appointments/views/main_scaffold.dart';

class OnboardingCompleteView extends StatefulWidget {
  final int age;
  final DateTime firstDayOfPeriod;
  final int cycleLength;
  final int periodDuration;
  final List<String> selectedSymptoms;
  final Map<String, List<String>> categorizedSymptoms;
  final String otherIssues;

  const OnboardingCompleteView({
    super.key,
    required this.age,
    required this.firstDayOfPeriod,
    required this.cycleLength,
    required this.periodDuration,
    required this.selectedSymptoms,
    this.categorizedSymptoms = const {},
    required this.otherIssues,
  });

  @override
  State<OnboardingCompleteView> createState() =>
      _OnboardingCompleteViewState();
}

class _OnboardingCompleteViewState extends State<OnboardingCompleteView> {
  bool _isLoading = false;

  // Diagnostic logging
  void _log(String message) {
    debugPrint('[OnboardingCompleteView] $message');
  }

  Future<void> _handleStartJourney(BuildContext context) async {
    if (_isLoading) {
      _log('Button click ignored: request already in progress.');
      return;
    }

    _log('Start My Journey button clicked.');

    setState(() {
      _isLoading = true;
    });

    try {
      // STEP 1: Save onboarding profile through Authentication service.
      _log('Step 1: Saving onboarding profile.');

      await Authentication.saveOnboardingProfile(
        age: widget.age,
        firstDayOfPeriod: widget.firstDayOfPeriod,
        cycleLength: widget.cycleLength,
        periodDuration: widget.periodDuration,
        selectedSymptoms: widget.selectedSymptoms,
        categorizedSymptoms: widget.categorizedSymptoms,
        otherIssues: widget.otherIssues,
      );

      _log('Step 1 completed: Profile saved.');

      // STEP 2: Fetch the updated profile from Supabase
      // and cache it securely through the Authentication service.
      _log('Step 2: Fetching updated profile and caching it.');

      final Map<String, dynamic>? refreshedProfile =
      await Authentication.fetchAndCacheProfile();

      if (refreshedProfile == null) {
        _log('Step 2 failed: Refreshed profile is null.');
        throw Exception('Unable to retrieve your updated profile.');
      }

      _log('Step 2 completed: Profile refreshed and cached.');
      _log('Cached profile field count: ${refreshedProfile.length}');

      // STEP 3: Navigate to Dashboard.
      if (!mounted) {
        _log('Widget is no longer mounted. Navigation cancelled.');
        return;
      }

      _log('Step 3: Navigating to dashboard.');

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (context) => MainScaffold(
            age: widget.age,
            firstDayOfPeriod: widget.firstDayOfPeriod,
            cycleLength: widget.cycleLength,
            selectedSymptoms: widget.selectedSymptoms,
            categorizedSymptoms: widget.categorizedSymptoms,
            otherIssues: widget.otherIssues,
          ),
        ),
            (route) => false,
      );

      _log('Dashboard navigation completed.');
    } catch (e, stackTrace) {
      _log('ERROR: Start My Journey failed: $e');
      _log('STACK TRACE: $stackTrace');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving profile: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });

        _log('Loading state reset.');
      }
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

              // Logo
              Image.asset(
                'assets/logo.png',
                width: 50,
                height: 50,
              ),

              const SizedBox(height: 24),

              // Progress Indicator - Full
              Container(
                height: 6,
                decoration: BoxDecoration(
                  color: const Color(0xFF5DADA4),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),

              const Spacer(flex: 2),

              // Success Checkmark
              Container(
                width: 80,
                height: 80,
                decoration: const BoxDecoration(
                  color: Color(0xFF5DADA4),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check,
                  color: Colors.white,
                  size: 48,
                ),
              ),

              const SizedBox(height: 40),

              // Title
              const Text(
                'You\'re all set!',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF2D2D2D),
                ),
              ),

              const SizedBox(height: 16),

              // Description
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

              // Start Journey Button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isLoading
                      ? null
                      : () => _handleStartJourney(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFE878B4),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                  child: _isLoading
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
              ),

              const Spacer(flex: 3),
            ],
          ),
        ),
      ),
    );
  }
}