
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

  // MANUAL EMAIL/PASSWORD SIGN-IN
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

      _log('Manual authentication started.');

      final user = await Authentication.authenticate(
        email: email,
        password: password,
        role: widget.role,
      );

      if (user == null) {
        throw Exception('Authentication returned no user.');
      }

      if (!mounted) return;

      _log('Manual authentication successful.');

      await _handleSuccessfulAuthentication();
    } catch (e, stackTrace) {
      _log('Manual authentication error: $e');
      _log('Stack trace: $stackTrace');

      _showError('Error: ${e.toString()}');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // GOOGLE SIGN-IN
  Future<void> _handleGoogleSignIn() async {
    if (_isLoading) return;

    setState(() {
      _isLoading = true;
    });

    try {
      _log('Google sign-in started.');

      final bool success =
      await Authentication.authenticateWithGoogle(
        role: widget.role,
      );

      if (!mounted) return;

      if (!success) {
        _showError('Google sign-in was not completed.');
        return;
      }

      _log('Google sign-in successful.');

      await _handleSuccessfulAuthentication();
    } catch (e, stackTrace) {
      _log('Google sign-in error: $e');
      _log('Stack trace: $stackTrace');

      _showError('Google sign-in failed: ${e.toString()}');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // COMMON PROFILE CHECK AND NAVIGATION
  Future<void> _handleSuccessfulAuthentication() async {
    final Map<String, dynamic>? profileData =
    await Authentication.fetchAndCacheProfile();

    if (!mounted) return;

    if (profileData == null) {
      _log('Profile unavailable. Navigating to onboarding.');
      _navigateToOnboarding();
      return;
    }

    final bool isComplete =
    Authentication.isProfileComplete(profileData);

    if (isComplete) {
      _log('Complete profile detected. Opening dashboard.');
      _navigateToDashboard(profileData);
    } else {
      _log('Incomplete profile detected. Opening onboarding.');
      _navigateToOnboarding();
    }
  }

  void _showError(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
      ),
    );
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

                // EMAIL FIELD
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

                // PASSWORD FIELD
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

                const SizedBox(height: 20),

                // GOOGLE SIGN-IN BUTTON
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed:
                    _isLoading ? null : _handleGoogleSignIn,
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFF2D2D2D),
                      padding: const EdgeInsets.symmetric(
                        vertical: 15,
                      ),
                      side: const BorderSide(
                        color: Color(0xFFDADADA),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Color(0xFF5DADA4),
                      ),
                    )
                        : Row(
                      mainAxisAlignment:
                      MainAxisAlignment.center,
                      children: [
                        // Image.asset(
                        //   'assets/google_logo.png',
                        //   height: 22,
                        //   width: 22,
                        // ),
                        const SizedBox(width: 12),
                        const Text(
                          'Continue with Google',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                // OR DIVIDER
                Row(
                  children: [
                    const Expanded(
                      child: Divider(color: Color(0xFFD0D0D0)),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                      ),
                      child: Text(
                        'OR',
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    const Expanded(
                      child: Divider(color: Color(0xFFD0D0D0)),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                // MANUAL EMAIL/PASSWORD BUTTON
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

