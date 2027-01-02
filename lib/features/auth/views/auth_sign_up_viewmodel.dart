import 'package:ferti_360/storage/base_viewmodel.dart';
import 'package:ferti_360/storage/storage.dart';
import 'package:ferti_360/storage/error_rectifier.dart';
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
  bool accountExists = false;
  DashboardArgs? dashboard;

  final ErrorRectifier errors = ErrorRectifier();
  ErrorStage _stage = ErrorStage.session;

  static final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  String? validateEmail(String value) =>
      _emailPattern.hasMatch(value.trim())
          ? null
          : 'Please enter a valid email address';

  String? validatePassword(String value) {
    final min = mode == AuthMode.signUp ? 8 : 6;
    return value.length < min
        ? 'Password must be at least $min characters'
        : null;
  }

  void switchTo(AuthMode next) {
    mode = next;
    accountExists = false;
    errors.clearAll();
    notifyListeners();
  }

  /// Already signed in: skip the form.
  Future<AuthDestination> restoreSession() =>
      _run(ErrorStage.session, () async {
        if (!await LoginApiService.isLoggedIn()) return AuthDestination.stay;
        return _route();
      });

  Future<AuthDestination> submit({
    required String name,
    required String email,
    required String password,
    required String code,
    required String role,
  }) {
    final user = email.trim().toLowerCase();
    final startMode = mode;
    final stage = switch (startMode) {
      AuthMode.signIn => ErrorStage.signIn,
      AuthMode.signUp => ErrorStage.signUp,
      AuthMode.verify => ErrorStage.verify,
    };

    return _run(stage, () async {
      if (startMode == AuthMode.signUp) {
        final confirmed = await LoginApiService.signUp(
            user, password,
            name: name.trim());
        if (!confirmed) {
          mode = AuthMode.verify;
          return AuthDestination.stay;
        }
      } else if (startMode == AuthMode.verify) {
        await LoginApiService.confirmSignUp(user, code.trim());
      }
      if (startMode != AuthMode.signIn) _stage = ErrorStage.autoLogin;
      mode = AuthMode.signIn;
      return _login(user, password, role);
    });
  }

  Future<AuthDestination> signInWithGoogle({required String role}) =>
      _run(ErrorStage.google, () async {
        await Storage.clearProfileData();
        final signedIn = await LoginApiService.loginWithGoogle(role: role);
        return signedIn ? _route() : AuthDestination.stay;
      });

  Future<AuthDestination> resendCode(String email) =>
      _run(ErrorStage.resend, () async {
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
      if (!ErrorRectifier.matches(e, ['usernotconfirmed', 'not confirmed'])) {
        rethrow;
      }
      await LoginApiService.resendCode(email);
      mode = AuthMode.verify;
      return AuthDestination.stay;
    }
    return _route();
  }

  /// The database decides, so an existing user never repeats onboarding.
  /// Network and server errors throw, so they never count as "new user".
  Future<AuthDestination> _route() async {
    if (_stage != ErrorStage.session) _stage = ErrorStage.profile;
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

  Future<AuthDestination> _run(
      ErrorStage stage, Future<AuthDestination> Function() action) async {
    if (isLoading) return AuthDestination.stay;
    _stage = stage;
    isLoading = true;
    accountExists = false;
    errors.clearAll();
    notifyListeners();

    try {
      return await action();
    } catch (e) {
      accountExists =
          ErrorRectifier.matches(e, ['usernameexists', 'already exists']);
      errors.show(e, _stage);
      return AuthDestination.stay;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    errors.dispose();
    super.dispose();
  }
}
