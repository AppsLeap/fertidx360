
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class Storage {
  Storage._();

  static const FlutterSecureStorage _secureStorage =
  FlutterSecureStorage();

  static const String _profileKey = 'patient_profile_data';
  static const String _roleKey = 'patient_role';

  static Future<void> saveProfileData(
      Map<String, dynamic> profileData,
      ) async {
    await _secureStorage.write(
      key: _profileKey,
      value: jsonEncode(profileData),
    );
  }

  static Future<Map<String, dynamic>?> getProfileData() async {
    final String? storedData =
    await _secureStorage.read(key: _profileKey);

    if (storedData == null || storedData.isEmpty) {
      return null;
    }

    final dynamic decoded = jsonDecode(storedData);

    if (decoded is Map<String, dynamic>) {
      return decoded;
    }

    return null;
  }

  static Future<void> updateProfileData(
      Map<String, dynamic> updatedData,
      ) async {
    final existing = await getProfileData() ?? {};
    existing.addAll(updatedData);
    await saveProfileData(existing);
  }

  static Future<void> saveRole(String role) async {
    await _secureStorage.write(key: _roleKey, value: role);
  }

  static Future<String?> getRole() async {
    return _secureStorage.read(key: _roleKey);
  }

  static Future<void> clearProfileData() async {
    await _secureStorage.delete(key: _profileKey);
    await _secureStorage.delete(key: _roleKey);
  }

  static Future<void> clearAllStorage() async {
    await _secureStorage.deleteAll();
  }
}
