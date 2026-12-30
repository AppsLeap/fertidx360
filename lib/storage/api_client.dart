import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class ApiException implements Exception {
  final int statusCode;
  final String message;
  final String? requestId;

  const ApiException({
    required this.statusCode,
    required this.message,
    this.requestId,
  });

  @override
  String toString() => 'API Error ($statusCode): $message';
}

class ApiClient {
  ApiClient._();

  static const String _tag = '[ApiClient]';

  static const String baseUrl =
      'https://1rkbn7gvw5.execute-api.ap-south-1.amazonaws.com/dev';

  static const String cognitoApiUrl =
      'https://cognito-idp.ap-south-1.amazonaws.com/';

  static const String clientId =
      '4cvm9lfdvvbec2r4b5nd1jt3t8';

  static void _log(String message) {
    debugPrint('$_tag $message');
  }

  // --------------------------------------------------
  // GENERIC HTTP REQUEST
  // --------------------------------------------------

  static Future<Map<String, dynamic>> _request({
    required String method,
    required Uri uri,
    Map<String, dynamic>? body,
    String? idToken,
    Map<String, String>? additionalHeaders,
  }) async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (idToken != null && idToken.isNotEmpty)
        'Authorization': 'Bearer $idToken',
      ...?additionalHeaders,
    };

    try {
      late http.Response response;

      switch (method.toUpperCase()) {
        case 'GET':
          response = await http.get(uri, headers: headers);
          break;

        case 'POST':
          response = await http.post(
            uri,
            headers: headers,
            body: body == null ? null : jsonEncode(body),
          );
          break;

        case 'PUT':
          response = await http.put(
            uri,
            headers: headers,
            body: body == null ? null : jsonEncode(body),
          );
          break;

        case 'DELETE':
          response = await http.delete(
            uri,
            headers: headers,
            body: body == null ? null : jsonEncode(body),
          );
          break;

        default:
          throw UnsupportedError(
            'Unsupported HTTP method: $method',
          );
      }

      _log(
        '$method ${uri.path} -> ${response.statusCode}',
      );

      final dynamic decoded = response.body.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(response.body);

      if (response.statusCode < 200 ||
          response.statusCode >= 300) {
        final Map<String, dynamic> errorData =
        decoded is Map<String, dynamic> ? decoded : {};

        final message =
            errorData['message']?.toString() ??
                errorData['Message']?.toString() ??
                'Something went wrong. Please try again.';

        final requestId =
            response.headers['x-amzn-requestid'] ??
                response.headers['x-amz-apigw-id'];

        _log('Request failed: ${response.statusCode}');

        throw ApiException(
          statusCode: response.statusCode,
          message: message,
          requestId: requestId,
        );
      }

      if (decoded is Map<String, dynamic>) {
        return decoded;
      }

      throw const FormatException(
        'Invalid JSON response received from server.',
      );
    } catch (e) {
      if (e is ApiException) rethrow;

      _log('HTTP request failed: $e');
      rethrow;
    }
  }

  // --------------------------------------------------
  // COGNITO HTTP REQUEST
  // --------------------------------------------------

  static Future<Map<String, dynamic>> cognitoRequest({
    required String target,
    required Map<String, dynamic> body,
  }) async {
    try {
      final response = await http.post(
        Uri.parse(cognitoApiUrl),
        headers: {
          'Content-Type': 'application/x-amz-json-1.1',
          'X-Amz-Target':
          'AWSCognitoIdentityProviderService.$target',
        },
        body: jsonEncode(body),
      );

      _log(
        'Cognito $target -> ${response.statusCode}',
      );

      final dynamic decoded = response.body.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(response.body);

      if (response.statusCode < 200 ||
          response.statusCode >= 300) {
        final errorData =
        decoded is Map<String, dynamic> ? decoded : {};

        throw ApiException(
          statusCode: response.statusCode,
          message:
          errorData['message']?.toString() ??
              errorData['Message']?.toString() ??
              errorData['__type']?.toString() ??
              'Cognito authentication failed.',
        );
      }

      if (decoded is! Map<String, dynamic>) {
        throw const FormatException(
          'Invalid Cognito response.',
        );
      }

      return decoded;
    } catch (e) {
      _log('Cognito request failed: $e');
      rethrow;
    }
  }

  // --------------------------------------------------
  // PATIENT API - CREATE
  // --------------------------------------------------

  static Future<Map<String, dynamic>> createPatient({
    required String idToken,
    required Map<String, dynamic> patientData,
  }) async {
    _log('Creating patient profile.');

    return _request(
      method: 'POST',
      uri: Uri.parse('$baseUrl/patient'),
      idToken: idToken,
      body: patientData,
    );
  }

  // --------------------------------------------------
  // PATIENT API - FETCH
  // --------------------------------------------------

  static Future<Map<String, dynamic>> getPatient({
    required String idToken,
    required String cognitoSub,
  }) async {
    _log('Fetching patient profile.');

    final uri = Uri.parse('$baseUrl/patient').replace(
      queryParameters: {
        'cognitoSub': cognitoSub,
      },
    );

    return _request(
      method: 'GET',
      uri: uri,
      idToken: idToken,
    );
  }

  // --------------------------------------------------
  // PATIENT API - UPDATE
  // --------------------------------------------------

  static Future<Map<String, dynamic>> updatePatient({
    required String idToken,
    required Map<String, dynamic> patientData,
  }) async {
    _log('Updating patient profile.');

    return _request(
      method: 'PUT',
      uri: Uri.parse('$baseUrl/patient'),
      idToken: idToken,
      body: patientData,
    );
  }

  // --------------------------------------------------
  // CREATE OR UPDATE PATIENT
  // --------------------------------------------------

  static Future<Map<String, dynamic>> createOrUpdatePatient({
    required String idToken,
    required Map<String, dynamic> patientData,
  }) async {
    try {
      return await createPatient(
        idToken: idToken,
        patientData: patientData,
      );
    } on ApiException catch (e) {
      if (e.statusCode != 409) rethrow;

      _log('Duplicate patient detected. Falling back to PUT.');

      return updatePatient(
        idToken: idToken,
        patientData: patientData,
      );
    }
  }

  // --------------------------------------------------
  // DAILY LOGS API
  // --------------------------------------------------

  /// [from] and [to] are yyyy-MM-dd.
  static Future<Map<String, dynamic>> getDailyLogs({
    required String idToken,
    required String from,
    required String to,
  }) {
    return _request(
      method: 'GET',
      uri: Uri.parse('$baseUrl/patient/daily-logs').replace(
        queryParameters: {'from': from, 'to': to},
      ),
      idToken: idToken,
    );
  }

  /// Creates or updates the log for `log['log_date']`.
  static Future<Map<String, dynamic>> saveDailyLog({
    required String idToken,
    required Map<String, dynamic> log,
  }) {
    return _request(
      method: 'POST',
      uri: Uri.parse('$baseUrl/patient/daily-logs'),
      idToken: idToken,
      body: log,
    );
  }

  // --------------------------------------------------
  // OTHER HTTP METHODS
  // --------------------------------------------------

  static Future<Map<String, dynamic>> deleteRequest({
    required String endpoint,
    required String idToken,
    Map<String, dynamic>? body,
  }) {
    return _request(
      method: 'DELETE',
      uri: Uri.parse('$baseUrl$endpoint'),
      idToken: idToken,
      body: body,
    );
  }
}
