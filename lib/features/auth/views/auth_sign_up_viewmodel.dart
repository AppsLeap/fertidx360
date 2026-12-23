import 'package:flutter/foundation.dart';
import 'package:ferti_360/storage/base_viewmodel.dart';
import 'package:ferti_360/storage/storage.dart';
import 'login_api_service.dart';

enum AuthMode { signIn, signUp, verify }

/// Where the view should go. [stay] keeps the user on this screen.
enum AuthDestination { dashboard, onboarding, stay }

/// Values the dashboard needs, parsed from the backend profile.
class DashboardArgs {
  DashboardArgs.fromProfile(Map<String, dynamic> p)
      : age = _toInt(p['age'], 25),
        firstDayOfPeriod =
            DateTime.tryParse('${p['first_day_of_period']}') ?? DateTime.now(),
        cycleLength = _toInt(p['cycle_length'], 28),
        selectedSymptoms = _toList(p['selected_symptoms']),
        categorizedSymptoms = p['categorized_symptoms'] is Map
            ? (p['categorized_symptoms'] as Map)
            .map((k, v) => MapEntry('$k', _toList(v)))
            : <String, List<String>>{},
        otherIssues = p['other_issues']?.toString() ?? '';

  final int age;
  final DateTime firstDayOfPeriod;
  final int cycleLength;
  final List<String> selectedSymptoms;
  final Map<String, List<String>> categorizedSymptoms;
  final String otherIssues;

  static int _toInt(dynamic v, int fallback) =>
      int.tryParse('$v') ?? fallback;

  static List<String> _toList(dynamic v) =>
      v is List ? v.map((e) => '$e').toList() : <String>[];
}

class AuthSignupViewModel extends BaseViewModel {
  AuthMode mode = AuthMode.signIn;
  bool isLoading = false;
  String? errorMessage;
  bool accountExists = false;
  DashboardArgs? dashboard;

  static final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  String? validateEmail(String? value) =>
      _emailPattern.hasMatch(value?.trim() ?? '')
          ? null
          : 'Please enter a valid email address';

  String? validatePassword(String? value) {
    final min = mode == AuthMode.signUp ? 8 : 6;
    return (value?.length ?? 0) < min
        ? 'Password must be at least $min characters'
        : null;
  }

  void switchTo(AuthMode next) {
    mode = next;
    errorMessage = null;
    accountExists = false;
    notifyListeners();
  }

  /// Already signed in: skip the form.
  Future<AuthDestination> restoreSession() => _run(() async {
    if (!await LoginApiService.isLoggedIn()) return AuthDestination.stay;
    return _route();
  });

  Future<AuthDestination> submit({
    required String email,
    required String password,
    required String code,
    required String role,
  }) {
    final user = email.trim().toLowerCase();
    return _run(() async {
      if (mode == AuthMode.signUp) {
        final confirmed = await LoginApiService.signUp(user, password);
        if (!confirmed) {
          mode = AuthMode.verify;
          return AuthDestination.stay;
        }
      } else if (mode == AuthMode.verify) {
        await LoginApiService.confirmSignUp(user, code.trim());
      }
      mode = AuthMode.signIn;
      return _login(user, password, role);
    });
  }

  Future<AuthDestination> signInWithGoogle({required String role}) =>
      _run(() async {
        await Storage.clearProfileData();
        final signedIn = await LoginApiService.loginWithGoogle(role: role);
        return signedIn ? _route() : AuthDestination.stay;
      });

  Future<AuthDestination> resendCode(String email) => _run(() async {
    await LoginApiService.resendCode(email.trim().toLowerCase());
    return AuthDestination.stay;
  });

  Future<AuthDestination> _login(
      String email, String password, String role) async {
    // Never show a previous user's cached profile.
    await Storage.clearProfileData();
    try {
      await LoginApiService.loginWithEmail(
          email: email, password: password, role: role);
    } catch (e) {
      if (!_matches(e, ['usernotconfirmed', 'not confirmed'])) rethrow;
      await LoginApiService.resendCode(email);
      mode = AuthMode.verify;
      return AuthDestination.stay;
    }
    return _route();
  }

  /// The database decides, so an existing user never repeats onboarding.
  /// Network and server errors throw, so they never count as "new user".
  Future<AuthDestination> _route() async {
    final profile = await LoginApiService.fetchPatientProfile();
    if (profile == null || !isProfileComplete(profile)) {
      return AuthDestination.onboarding;
    }
    dashboard = DashboardArgs.fromProfile(profile);
    return AuthDestination.dashboard;
  }

  bool isProfileComplete(Map<String, dynamic> profile) => [
    'age',
    'first_day_of_period',
    'cycle_length',
    'period_duration',
  ].every((key) => '${profile[key] ?? ''}'.trim().isNotEmpty);

  bool _matches(Object e, List<String> needles) {
    final text = e.toString().toLowerCase();
    return needles.any(text.contains);
  }

  String _messageFor(Object e) {
    // Same message for both, matching the "new user tries sign in" case.
    if (_matches(e, [
      'notauthorized',
      'incorrect username or password',
      'usernotfound',
      'user does not exist',
    ])) {
      return 'Incorrect email or password.';
    }
    if (_matches(e, ['usernameexists', 'already exists'])) {
      accountExists = true;
      return 'An account with this email already exists. Please sign in.';
    }
    if (_matches(e, ['invalidpassword', 'password did not conform'])) {
      return 'Use upper and lower case letters, a number and a symbol.';
    }
    if (_matches(e, ['codemismatch', 'expiredcode', 'verification code'])) {
      return 'That code is wrong or has expired.';
    }
    if (_matches(e, ['socketexception', 'failed host lookup', 'timeout'])) {
      return 'No connection. Check your internet and try again.';
    }
    return 'Something went wrong. Please try again.';
  }

  Future<AuthDestination> _run(
      Future<AuthDestination> Function() action) async {
    if (isLoading) return AuthDestination.stay;
    isLoading = true;
    errorMessage = null;
    accountExists = false;
    notifyListeners();

    try {
      return await action();
    } catch (e) {
      debugPrint('[AuthSignupViewModel] $e');
      errorMessage = _messageFor(e);
      return AuthDestination.stay;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }
}
