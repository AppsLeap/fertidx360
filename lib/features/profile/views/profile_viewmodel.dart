import 'package:flutter/foundation.dart';
import 'package:ferti_360/storage//base_viewmodel.dart';
import 'package:ferti_360/features/auth/views/login_api_service.dart';
import 'package:ferti_360/storage/storage.dart';

// ---------------------------------------------------------------------------
// Repository (Dependency Inversion: the view model never touches storage or
// auth services directly)
// ---------------------------------------------------------------------------

abstract class ProfileRepository {
  /// Locally cached profile, or null when nothing is stored.
  Future<Map<String, dynamic>?> loadProfile();

  /// Ends the session and wipes everything stored on the device.
  Future<void> clearSession();
}

class LocalProfileRepository implements ProfileRepository {
  const LocalProfileRepository();

  @override
  Future<Map<String, dynamic>?> loadProfile() => Storage.getProfileData();

  @override
  Future<void> clearSession() async {
    try {
      // Removes the ID token (and the saved sign-in email).
      await LoginApiService.signOut();
    } finally {
      // Always wipe everything: tokens, role, email and cached profile data,
      // even if the sign-out step above failed.
      await Storage.clearAllStorage();
    }
  }
}

// ---------------------------------------------------------------------------
// UI models
// ---------------------------------------------------------------------------

class SymptomGroup {
  const SymptomGroup({required this.title, required this.symptoms});

  final String title;
  final List<String> symptoms;
}

class ProfileData {
  const ProfileData({
    required this.email,
    required this.role,
    required this.age,
    required this.lastPeriodStart,
    required this.cycleLength,
    required this.periodDuration,
    required this.selectedSymptoms,
    required this.symptomGroups,
    required this.otherIssues,
  });

  final String email;
  final String role;
  final int age;
  final String lastPeriodStart;
  final int cycleLength;
  final int periodDuration;
  final List<String> selectedSymptoms;
  final List<SymptomGroup> symptomGroups;
  final String otherIssues;

  bool get hasGroupedSymptoms => symptomGroups.isNotEmpty;
  bool get hasFlatSymptoms => selectedSymptoms.isNotEmpty;
  bool get hasSymptoms => hasGroupedSymptoms || hasFlatSymptoms;

  /// Backend category keys mapped to their display titles (display order).
  static const List<MapEntry<String, String>> _categoryTitles = [
    MapEntry('Pre-Menstrual', 'Before Menstruation (Pre-Menstrual)'),
    MapEntry('During Menstruation', 'During Menstruation'),
    MapEntry('Post-Menstrual', 'After Menstruation (Post-Menstrual)'),
  ];

  factory ProfileData.fromMap(Map<String, dynamic> map) {
    final categorized = _toCategorized(map['categorized_symptoms']);

    return ProfileData(
      email: _toText(map['email'], 'N/A'),
      role: _toText(map['role'], 'Patient'),
      age: _toInt(map['age']),
      lastPeriodStart: formatDate(map['first_day_of_period']?.toString()),
      cycleLength: _toInt(map['cycle_length']),
      periodDuration: _toInt(map['period_duration']),
      selectedSymptoms: _toStringList(map['selected_symptoms']),
      symptomGroups: [
        for (final entry in _categoryTitles)
          if ((categorized[entry.key] ?? const <String>[]).isNotEmpty)
            SymptomGroup(
              title: entry.value,
              symptoms: categorized[entry.key]!,
            ),
      ],
      otherIssues: map['other_issues']?.toString() ?? '',
    );
  }

  static String formatDate(String? value) {
    if (value == null || value.isEmpty) return 'N/A';
    final date = DateTime.tryParse(value);
    if (date == null) return value;
    return '${date.day.toString().padLeft(2, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-${date.year}';
  }

  static String _toText(dynamic value, String fallback) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? fallback : text;
  }

  static int _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static List<String> _toStringList(dynamic value) {
    if (value is List) return value.map((e) => e.toString()).toList();
    return const <String>[];
  }

  static Map<String, List<String>> _toCategorized(dynamic value) {
    final result = <String, List<String>>{};
    if (value is Map) {
      value.forEach((key, list) {
        if (list is List) {
          result[key.toString()] = list.map((e) => e.toString()).toList();
        }
      });
    }
    return result;
  }
}

// ---------------------------------------------------------------------------
// View model
// ---------------------------------------------------------------------------

class ProfileViewModel extends BaseViewModel {
  ProfileViewModel({ProfileRepository? repository})
      : _repository = repository ?? const LocalProfileRepository() {
    Storage.profileVersion.addListener(loadProfile);
  }

  final ProfileRepository _repository;

  bool _isLoading = true;
  bool _isLoggingOut = false;
  bool _disposed = false;
  String _errorMessage = '';
  ProfileData? _profile;

  bool get isLoading => _isLoading;
  bool get isLoggingOut => _isLoggingOut;
  String get errorMessage => _errorMessage;
  bool get hasError => _errorMessage.isNotEmpty;
  ProfileData? get profile => _profile;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// Loads the profile exclusively from local secure storage.
  Future<void> loadProfile() async {
    // Show the spinner on the first load only, not on later refreshes.
    _isLoading = _profile == null;
    _errorMessage = '';
    _notify();

    try {
      final cached = await _repository.loadProfile();

      if (cached == null || cached.isEmpty) {
        _errorMessage =
        'No profile data found in local storage. Please complete onboarding.';
      } else {
        _profile = ProfileData.fromMap(Map<String, dynamic>.from(cached));
      }
    } catch (e) {
      _errorMessage = 'Unable to load profile from local storage: $e';
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  /// Clears the session and all local data.
  /// Returns null on success, otherwise an error message for the UI.
  Future<String?> logout() async {
    if (_isLoggingOut) return null;
    _isLoggingOut = true;
    _notify();

    try {
      await _repository.clearSession();
      _profile = null;
      return null;
    } catch (e) {
      debugPrint('[ProfileViewModel] Logout failed: $e');
      return 'Error logging out: $e';
    } finally {
      _isLoggingOut = false;
      _notify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    Storage.profileVersion.removeListener(loadProfile);
    super.dispose();
  }
}
