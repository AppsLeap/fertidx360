
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Responsible only for local secure profile storage.
class Storage {
  Storage._();

  static const FlutterSecureStorage _secureStorage =
  FlutterSecureStorage();

  static const String _profileKey = 'patient_profile_data';

  /// Saves the complete profile locally.
  static Future<void> saveProfileData(
      Map<String, dynamic> profileData,
      ) async {
    try {
      _log('Saving profile locally.');

      await _secureStorage.write(
        key: _profileKey,
        value: jsonEncode(profileData),
      );

      _log('Profile saved successfully.');
    } catch (e, stackTrace) {
      _log('Profile save failed: $e');
      _log('Stack trace: $stackTrace');

      rethrow;
    }
  }

  /// Retrieves the complete cached profile.
  static Future<Map<String, dynamic>?> getProfileData() async {
    try {
      _log('Reading cached profile.');

      final String? storedData =
      await _secureStorage.read(key: _profileKey);

      if (storedData == null || storedData.isEmpty) {
        _log('No profile found in secure storage.');
        return null;
      }

      final dynamic decodedData = jsonDecode(storedData);

      if (decodedData is Map<String, dynamic>) {
        _log('Profile retrieved successfully.');
        return decodedData;
      }

      _log('Stored profile format is invalid.');
      return null;
    } catch (e, stackTrace) {
      _log('Profile read failed: $e');
      _log('Stack trace: $stackTrace');

      rethrow;
    }
  }

  /// Retrieves a single cached field.
  static Future<dynamic> getProfileField(
      String fieldName,
      ) async {
    final Map<String, dynamic>? profileData =
    await getProfileData();

    return profileData?[fieldName];
  }

  /// Updates selected fields in the cached profile.
  static Future<void> updateProfileData(
      Map<String, dynamic> updatedData,
      ) async {
    try {
      _log('Updating cached profile.');

      final Map<String, dynamic> existingData =
          await getProfileData() ?? {};

      existingData.addAll(updatedData);

      await saveProfileData(existingData);

      _log('Cached profile updated.');
    } catch (e, stackTrace) {
      _log('Profile update failed: $e');
      _log('Stack trace: $stackTrace');

      rethrow;
    }
  }

  /// Deletes the cached patient profile.
  static Future<void> clearProfileData() async {
    try {
      _log('Deleting cached profile.');

      await _secureStorage.delete(key: _profileKey);

      _log('Cached profile deleted.');
    } catch (e, stackTrace) {
      _log('Profile deletion failed: $e');
      _log('Stack trace: $stackTrace');

      rethrow;
    }
  }

  /// Deletes all secure storage data.
  static Future<void> clearAllStorage() async {
    try {
      _log('Clearing all secure storage.');

      await _secureStorage.deleteAll();

      _log('All secure storage cleared.');
    } catch (e, stackTrace) {
      _log('Secure storage clearing failed: $e');
      _log('Stack trace: $stackTrace');

      rethrow;
    }
  }

  static void _log(String message) {
    print('[Storage] $message');
  }
}
