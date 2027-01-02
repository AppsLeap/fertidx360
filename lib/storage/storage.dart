import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class Storage {
  Storage._();

  static const String _idTokenKey = 'cognito_id_token';

  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage();

  static const String _profileKey = 'patient_profile_data';
  static const String _roleKey = 'patient_role';
  static const String _emailKey = 'patient_email';

  /// Changes whenever the stored profile is saved.
  static final ValueNotifier<int> profileVersion = ValueNotifier<int>(0);

  static Future<void> saveIdToken(String idToken) async {
    if (idToken.trim().isEmpty) {
      throw Exception('Cannot store an empty ID token.');
    }

    await _secureStorage.write(
      key: _idTokenKey,
      value: idToken,
    );

    debugPrint('[Storage] ID token saved successfully.');
  }

  static Future<String?> getIdToken() async {
    return _secureStorage.read(key: _idTokenKey);
  }

  static Future<void> clearIdToken() async {
    await _secureStorage.delete(key: _idTokenKey);
    debugPrint('[Storage] ID token cleared.');
  }

  /// Moves the fields inside "data" to the top level.
  static Map<String, dynamic> _flatten(Map<String, dynamic> profile) {
    final data = profile['data'];
    if (data is! Map) return profile;
    return {...profile, ...Map<String, dynamic>.from(data)}..remove('data');
  }

  static Future<void> saveProfileData(
      Map<String, dynamic> profileData,
      ) async {
    await _secureStorage.write(
      key: _profileKey,
      value: jsonEncode(_flatten(profileData)),
    );
    profileVersion.value++;
  }

  static Future<Map<String, dynamic>?> getProfileData() async {
    final String? storedData = await _secureStorage.read(key: _profileKey);

    if (storedData == null || storedData.isEmpty) {
      return null;
    }

    final dynamic decoded = jsonDecode(storedData);

    if (decoded is Map<String, dynamic>) {
      return _flatten(decoded);
    }

    return null;
  }

  static Future<void> updateProfileData(
      Map<String, dynamic> updatedData,
      ) async {
    final existing = await getProfileData() ?? {};
    existing.addAll(_flatten(updatedData));
    await saveProfileData(existing);
  }

  static Future<void> saveRole(String role) async {
    await _secureStorage.write(key: _roleKey, value: role);
  }

  static Future<String?> getRole() async {
    return _secureStorage.read(key: _roleKey);
  }

  /// Email typed on the sign-in screen. Used only as a fallback when the ID
  /// token has no `email` claim. The password is never stored.
  static Future<void> saveEmail(String email) async {
    await _secureStorage.write(key: _emailKey, value: email);
  }

  static Future<String?> getEmail() async {
    return _secureStorage.read(key: _emailKey);
  }

  static Future<void> clearEmail() async {
    await _secureStorage.delete(key: _emailKey);
  }

  static Future<void> clearProfileData() async {
    await _secureStorage.delete(key: _profileKey);
    await _secureStorage.delete(key: _roleKey);
    await _secureStorage.delete(key: _emailKey);
  }

  static Future<void> clearAllStorage() async {
    await _secureStorage.deleteAll();
  }
}
