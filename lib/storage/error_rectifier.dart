import 'package:flutter/material.dart';

/// Which request failed. The same exception means different things in
/// different steps, so the message depends on this.
enum ErrorStage { session, signIn, signUp, autoLogin, verify, resend, google, profile }

/// Reusable error state for any screen.
///
/// 1. Create one per screen (or per viewmodel) and dispose it.
/// 2. Listen to it with a ListenableBuilder.
/// 3. Call [show] in catch blocks and [clear] when a text box is tapped.
class ErrorRectifier extends ChangeNotifier {
  String? _general;
  final Map<String, String> _fields = {};

  String? get general => _general;
  String? fieldError(String field) => _fields[field];

  void show(Object error, ErrorStage stage) {
    // The raw error stays in the log so the real cause is never lost.
    debugPrint('[ErrorRectifier] ${stage.name}: $error');
    _general = messageFor(error, stage);
    notifyListeners();
  }

  /// Pass a map of field name to error text (null means valid).
  bool validate(Map<String, String?> results) {
    _fields.clear();
    _general = null;
    results.forEach((field, message) {
      if (message != null) _fields[field] = message;
    });
    notifyListeners();
    return _fields.isEmpty;
  }

  /// For form rules that are not exceptions and not tied to one text box.
  void showMessage(String message) {
    _general = message;
    notifyListeners();
  }

  /// Clears the form error, plus the tapped field's error.
  void clear([String? field]) {
    final removedField = _fields.remove(field) != null;
    if (_general == null && !removedField) return;
    _general = null;
    notifyListeners();
  }

  void clearAll() {
    _general = null;
    _fields.clear();
    notifyListeners();
  }

  static bool matches(Object error, List<String> needles) {
    final text = error.toString().toLowerCase();
    return needles.any(text.contains);
  }

  static String messageFor(Object e, ErrorStage stage) {
    if (matches(e, ['socketexception', 'failed host lookup', 'timeout'])) {
      return 'No connection. Check your internet and try again.';
    }
    if (matches(e, ['usernameexists', 'already exists'])) {
      return 'An account with this email already exists. Please sign in.';
    }
    if (matches(e, ['invalidpassword', 'password did not conform'])) {
      return 'Use upper and lower case letters, a number and a symbol.';
    }
    if (matches(e, ['codemismatch', 'expiredcode', 'verification code'])) {
      return 'That code is wrong or has expired.';
    }
    if (matches(e, ['limitexceeded', 'toomanyrequests'])) {
      return 'Too many attempts. Wait a few minutes and try again.';
    }

    // Stage decides the rest. "Incorrect password" is only for sign in.
    switch (stage) {
      case ErrorStage.signIn:
        if (matches(e, [
          'notauthorized',
          'incorrect username or password',
          'usernotfound',
          'user does not exist',
        ])) {
          return 'Incorrect email or password.';
        }
        return 'Could not sign in. Please try again.';
      case ErrorStage.signUp:
        return 'Could not create your account. Please try again.';
      case ErrorStage.autoLogin:
        return 'We could not sign you in automatically. If you have used this '
            'email before, sign in with that password.';
      case ErrorStage.verify:
        return 'Could not verify your email. Please try again.';
      case ErrorStage.resend:
        return 'Could not send a new code. Please try again.';
      case ErrorStage.google:
        return 'Google sign in failed. Please try again.';
      case ErrorStage.session:
        return 'Please sign in again.';
      case ErrorStage.profile:
        return 'You are signed in, but your profile could not be loaded.';
    }
  }
}
