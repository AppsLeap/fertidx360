
import 'package:flutter/material.dart';

import 'package:ferti_360/storage/authentication.dart';
import 'package:ferti_360/features/onboarding/views/onboarding_view.dart';
import 'package:ferti_360/features/appointments/views/main_scaffold.dart';

class AuthSignupView extends StatefulWidget {
  final String role;

  const AuthSignupView({
    super.key,
    required this.role,
  });

  @override
  State<AuthSignupView> createState() => _AuthSignupViewState();
}

class _AuthSignupViewState extends State<AuthSignupView> {
  final TextEditingController _emailController =
  TextEditingController();

  final TextEditingController _passwordController =
  TextEditingController();

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _log(String message) {
    print('[AuthSignupView] $message');
  }

  Future<void> _handleContinue() async {
    if (!_formKey.currentState!.validate()) {
      _log('Form validation failed.');
      return;
    }

    if (_isLoading) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final String email = _emailController.text.trim();
      final String password = _passwordController.text.trim();

      _log('Authentication service invoked.');

      // Authentication is handled by Authentication service.
      final user = await Authentication.authenticate(
        email: email,
        password: password,
        role: widget.role,
      );

      if (user == null) {
        throw Exception('Authentication returned no user.');
      }

      if (!mounted) return;

      _log('Authentication successful.');

      // Fetch the complete profile from Supabase
      // and cache it through the Authentication service.
      final Map<String, dynamic>? profileData =
      await Authentication.fetchAndCacheProfile();

      if (!mounted) return;

      if (profileData == null) {
        _log('Profile unavailable. Navigating to onboarding.');

        _navigateToOnboarding();
        return;
      }

      // Check profile completion.
      final bool isComplete =
      Authentication.isProfileComplete(profileData);

      if (isComplete) {
        _log('Complete profile detected. Opening dashboard.');

        _navigateToDashboard(profileData);
      } else {
        _log('Incomplete profile detected. Opening onboarding.');

        _navigateToOnboarding();
      }
    } catch (e, stackTrace) {
      _log('Authentication flow error: $e');
      _log('Stack trace: $stackTrace');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _navigateToOnboarding() {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (context) => const OnboardingView(),
      ),
          (route) => false,
    );
  }

  void _navigateToDashboard(
      Map<String, dynamic> profileData,
      ) {
    final int age = _toInt(profileData['age'], 25);

    final DateTime firstDayOfPeriod = _toDate(
      profileData['first_day_of_period'],
    );

    final int cycleLength =
    _toInt(profileData['cycle_length'], 28);

    final List<String> selectedSymptoms =
    _toStringList(profileData['selected_symptoms']);

    final String otherIssues =
        profileData['other_issues']?.toString() ?? '';

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (context) => MainScaffold(
          age: age,
          firstDayOfPeriod: firstDayOfPeriod,
          cycleLength: cycleLength,
          selectedSymptoms: selectedSymptoms,
          otherIssues: otherIssues,
        ),
      ),
          (route) => false,
    );
  }

  int _toInt(dynamic value, int fallback) {
    if (value is int) return value;

    if (value is num) return value.toInt();

    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }

  DateTime _toDate(dynamic value) {
    if (value is DateTime) return value;

    if (value != null) {
      try {
        return DateTime.parse(value.toString());
      } catch (_) {
        _log('Date parsing failed. Using fallback date.');
      }
    }

    return DateTime.now();
  }

  List<String> _toStringList(dynamic value) {
    if (value is List) {
      return value.map((item) => item.toString()).toList();
    }

    return <String>[];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F0),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                const Spacer(flex: 2),

                Image.asset(
                  'assets/logo.png',
                  width: 60,
                  height: 60,
                ),

                const SizedBox(height: 32),

                Text(
                  'Create Account\n(${widget.role})',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF5DADA4),
                    height: 1.2,
                  ),
                ),

                const SizedBox(height: 36),

                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  style: const TextStyle(
                    fontSize: 16,
                    color: Color(0xFF2D2D2D),
                  ),
                  decoration: InputDecoration(
                    labelText: 'Email / Username',
                    labelStyle: const TextStyle(
                      color: Color(0xFF7A7A7A),
                    ),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding:
                    const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 16,
                    ),
                  ),
                  validator: (value) {
                    if (value == null ||
                        value.isEmpty ||
                        !value.contains('@')) {
                      return 'Please enter a valid email address';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 16),

                TextFormField(
                  controller: _passwordController,
                  obscureText: true,
                  style: const TextStyle(
                    fontSize: 16,
                    color: Color(0xFF2D2D2D),
                  ),
                  decoration: InputDecoration(
                    labelText: 'Password',
                    labelStyle: const TextStyle(
                      color: Color(0xFF7A7A7A),
                    ),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding:
                    const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 16,
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.length < 6) {
                      return 'Password must be at least 6 characters';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 32),

                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed:
                    _isLoading ? null : _handleContinue,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF5DADA4),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        vertical: 16,
                      ),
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
                      'Continue',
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
      ),
    );
  }
}
