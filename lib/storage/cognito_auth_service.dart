
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_appauth/flutter_appauth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class CognitoAuthService {
  CognitoAuthService._();

  static final FlutterAppAuth _appAuth = FlutterAppAuth();

  static const FlutterSecureStorage _secureStorage =
  FlutterSecureStorage();

  // --------------------------------------------------
  // AWS COGNITO CONFIGURATION
  // --------------------------------------------------

  static const String region = 'ap-south-1';

  static const String userPoolId =
      'ap-south-1_sAhAs0SsB';

  static const String clientId =
      '4cvm9lfdvvbec2r4b5nd1jt3t8';

  static const String redirectUrl =
      'com.appsleap.fertidx360://callback';

  static const String signOutUrl =
      'com.appsleap.fertidx360://signout';

  static const String discoveryUrl =
      'https://cognito-idp.ap-south-1.amazonaws.com/'
      'ap-south-1_sAhAs0SsB/.well-known/openid-configuration';

  static const String cognitoApiUrl =
      'https://cognito-idp.ap-south-1.amazonaws.com/';

  static const List<String> scopes = [
    'openid',
    'email',
    'profile',
  ];

  // --------------------------------------------------
  // SECURE STORAGE KEYS
  // --------------------------------------------------

  static const String _accessTokenKey =
      'cognito_access_token';

  static const String _idTokenKey =
      'cognito_id_token';

  static const String _refreshTokenKey =
      'cognito_refresh_token';

  static const String _expiryKey =
      'cognito_token_expiry';

  static const String _authMethodKey =
      'cognito_auth_method';

  static const String _googleMethod = 'google';

  static const String _emailMethod = 'email';

  // --------------------------------------------------
  // LOGGING
  // --------------------------------------------------

  static void _log(String message) {
    debugPrint('[CognitoAuthService] $message');
  }

  // --------------------------------------------------
  // GOOGLE SIGN-IN
  // --------------------------------------------------

  static Future<bool> signInWithGoogle() async {
    _log('Google sign-in started.');

    try {
      final AuthorizationTokenResponse? result =
      await _appAuth.authorizeAndExchangeCode(
        AuthorizationTokenRequest(
          clientId,
          redirectUrl,
          discoveryUrl: discoveryUrl,
          scopes: scopes,
          additionalParameters: {
            'identity_provider': 'Google',
          },
        ),
      );

      if (result == null || result.accessToken == null) {
        throw Exception(
          'Cognito did not return an access token.',
        );
      }

      await _saveTokens(result);

      await _secureStorage.write(
        key: _authMethodKey,
        value: _googleMethod,
      );

      _log('Google sign-in successful.');
      _log('Google authentication tokens stored securely.');

      return true;
    } on FlutterAppAuthUserCancelledException {
      _log('Google sign-in cancelled by user.');
      return false;
    } catch (e, stackTrace) {
      _log('Google sign-in failed: $e');
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    }
  }

  // --------------------------------------------------
  // EMAIL AND PASSWORD SIGN-IN
  // --------------------------------------------------

  static Future<bool> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    _log('Email/password sign-in started.');
    _log('Username/email: $email');

    if (email.trim().isEmpty || password.isEmpty) {
      throw Exception('Email and password are required.');
    }

    try {
      final Map<String, dynamic> response =
      await _callCognitoApi(
        target:
        'AWSCognitoIdentityProviderService.InitiateAuth',
        body: {
          'AuthFlow': 'USER_PASSWORD_AUTH',
          'ClientId': clientId,
          'AuthParameters': {
            'USERNAME': email.trim(),
            'PASSWORD': password,
          },
        },
      );

      // Cognito can return a challenge instead of tokens.
      if (response.containsKey('ChallengeName')) {
        final challenge =
        response['ChallengeName']?.toString();

        _log('Cognito authentication challenge: $challenge');

        throw Exception(
          'Cognito requires an additional authentication step: '
              '$challenge. Challenge handling is not implemented yet.',
        );
      }

      final authResult =
      response['AuthenticationResult'];

      if (authResult is! Map<String, dynamic>) {
        throw Exception(
          'Cognito did not return an authentication result.',
        );
      }

      final accessToken =
      authResult['AccessToken']?.toString();

      final idToken =
      authResult['IdToken']?.toString();

      final refreshToken =
      authResult['RefreshToken']?.toString();

      if (accessToken == null || idToken == null) {
        throw Exception(
          'Cognito did not return the required tokens.',
        );
      }

      final expiresIn =
          (authResult['ExpiresIn'] as num?)?.toInt() ??
              3600;

      await _saveEmailTokens(
        accessToken: accessToken,
        idToken: idToken,
        refreshToken: refreshToken,
        expiresIn: expiresIn,
      );

      await _secureStorage.write(
        key: _authMethodKey,
        value: _emailMethod,
      );

      _log('Email/password sign-in successful.');
      _log('Access token stored.');
      _log('ID token stored.');
      _log(
        refreshToken != null
            ? 'Refresh token stored.'
            : 'Cognito did not return a refresh token.',
      );

      return true;
    } catch (e, stackTrace) {
      _log('Email/password sign-in failed: $e');
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    }
  }

  // --------------------------------------------------
  // COGNITO API REQUEST
  // --------------------------------------------------

  static Future<Map<String, dynamic>> _callCognitoApi({
    required String target,
    required Map<String, dynamic> body,
  }) async {
    final HttpClient client = HttpClient();

    try {
      final Uri uri = Uri.parse(cognitoApiUrl);

      final HttpClientRequest request =
      await client.postUrl(uri);

      request.headers.set(
        HttpHeaders.contentTypeHeader,
        'application/x-amz-json-1.1',
      );

      request.headers.set(
        'X-Amz-Target',
        target,
      );

      request.add(utf8.encode(jsonEncode(body)));

      final HttpClientResponse response =
      await request.close();

      final String responseBody =
      await response.transform(utf8.decoder).join();

      final dynamic decoded =
      jsonDecode(responseBody);

      if (response.statusCode < 200 ||
          response.statusCode >= 300) {
        String errorMessage = 'Cognito request failed.';

        if (decoded is Map<String, dynamic>) {
          errorMessage =
              decoded['message']?.toString() ??
                  decoded['Message']?.toString() ??
                  decoded['__type']?.toString() ??
                  errorMessage;
        }

        _log(
          'Cognito API returned HTTP ${response.statusCode}.',
        );

        throw Exception(errorMessage);
      }

      if (decoded is! Map<String, dynamic>) {
        throw Exception(
          'Invalid response received from Cognito.',
        );
      }

      return decoded;
    } finally {
      client.close(force: true);
    }
  }

  // --------------------------------------------------
  // SAVE GOOGLE TOKENS
  // --------------------------------------------------

  static Future<void> _saveTokens(
      AuthorizationTokenResponse result,
      ) async {
    if (result.accessToken == null) {
      throw Exception('Access token is missing.');
    }

    await _secureStorage.write(
      key: _accessTokenKey,
      value: result.accessToken,
    );

    if (result.idToken != null) {
      await _secureStorage.write(
        key: _idTokenKey,
        value: result.idToken,
      );
    }

    if (result.refreshToken != null) {
      await _secureStorage.write(
        key: _refreshTokenKey,
        value: result.refreshToken,
      );
    }

    final expiry =
        result.accessTokenExpirationDateTime ??
            DateTime.now().add(
              const Duration(minutes: 55),
            );

    await _secureStorage.write(
      key: _expiryKey,
      value: expiry.toIso8601String(),
    );

    _log('Google tokens saved in secure storage.');
  }

  // --------------------------------------------------
  // SAVE EMAIL/PASSWORD TOKENS
  // --------------------------------------------------

  static Future<void> _saveEmailTokens({
    required String accessToken,
    required String idToken,
    required String? refreshToken,
    required int expiresIn,
  }) async {
    await _secureStorage.write(
      key: _accessTokenKey,
      value: accessToken,
    );

    await _secureStorage.write(
      key: _idTokenKey,
      value: idToken,
    );

    if (refreshToken != null) {
      await _secureStorage.write(
        key: _refreshTokenKey,
        value: refreshToken,
      );
    } else {
      await _secureStorage.delete(
        key: _refreshTokenKey,
      );
    }

    final expiry = DateTime.now().add(
      Duration(seconds: expiresIn),
    );

    await _secureStorage.write(
      key: _expiryKey,
      value: expiry.toIso8601String(),
    );

    _log('Email authentication tokens saved securely.');
  }

  // --------------------------------------------------
  // GET ACCESS TOKEN
  // --------------------------------------------------

  static Future<String?> getAccessToken() async {
    _log('Checking access token.');

    final String? token =
    await _secureStorage.read(
      key: _accessTokenKey,
    );

    final String? expiryString =
    await _secureStorage.read(
      key: _expiryKey,
    );

    if (token == null || expiryString == null) {
      _log('Access token or expiry not found.');
      return null;
    }

    final expiry = DateTime.tryParse(expiryString);

    if (expiry == null) {
      _log('Invalid token expiry.');
      await signOutLocal();
      return null;
    }

    if (DateTime.now().isBefore(expiry)) {
      _log('Access token is still valid.');
      return token;
    }

    _log('Access token expired. Refreshing token.');

    return _refreshAccessToken();
  }

  // --------------------------------------------------
  // REFRESH ACCESS TOKEN
  // --------------------------------------------------

  static Future<String?> _refreshAccessToken() async {
    final String? authMethod =
    await _secureStorage.read(
      key: _authMethodKey,
    );

    if (authMethod == _emailMethod) {
      _log('Using Cognito REFRESH_TOKEN_AUTH.');
      return _refreshEmailAccessToken();
    }

    _log('Using OAuth refresh token flow.');
    return _refreshGoogleAccessToken();
  }

  // --------------------------------------------------
  // REFRESH EMAIL AUTHENTICATION TOKEN
  // --------------------------------------------------

  static Future<String?> _refreshEmailAccessToken() async {
    final String? refreshToken =
    await _secureStorage.read(
      key: _refreshTokenKey,
    );

    if (refreshToken == null) {
      _log('Email refresh token unavailable.');
      await signOutLocal();
      return null;
    }

    try {
      final response = await _callCognitoApi(
        target:
        'AWSCognitoIdentityProviderService.InitiateAuth',
        body: {
          'AuthFlow': 'REFRESH_TOKEN_AUTH',
          'ClientId': clientId,
          'AuthParameters': {
            'REFRESH_TOKEN': refreshToken,
          },
        },
      );

      final authResult =
      response['AuthenticationResult'];

      if (authResult is! Map<String, dynamic>) {
        throw Exception(
          'Cognito did not return refreshed tokens.',
        );
      }

      final String? newAccessToken =
      authResult['AccessToken']?.toString();

      final String? newIdToken =
      authResult['IdToken']?.toString();

      if (newAccessToken == null) {
        throw Exception(
          'Refreshed access token is missing.',
        );
      }

      final int expiresIn =
          (authResult['ExpiresIn'] as num?)?.toInt() ??
              3600;

      await _saveEmailTokens(
        accessToken: newAccessToken,
        idToken: newIdToken ??
            await _secureStorage.read(
              key: _idTokenKey,
            ) ??
            '',
        refreshToken:
        authResult['RefreshToken']?.toString() ??
            refreshToken,
        expiresIn: expiresIn,
      );

      _log('Email authentication token refreshed.');

      return newAccessToken;
    } catch (e, stackTrace) {
      _log('Email token refresh failed: $e');
      debugPrintStack(stackTrace: stackTrace);

      await signOutLocal();
      return null;
    }
  }

  // --------------------------------------------------
  // REFRESH GOOGLE AUTHENTICATION TOKEN
  // --------------------------------------------------

  static Future<String?> _refreshGoogleAccessToken() async {
    final String? refreshToken =
    await _secureStorage.read(
      key: _refreshTokenKey,
    );

    if (refreshToken == null) {
      _log('Google refresh token unavailable.');
      await signOutLocal();
      return null;
    }

    try {
      final TokenResponse? result =
      await _appAuth.token(
        TokenRequest(
          clientId,
          redirectUrl,
          discoveryUrl: discoveryUrl,
          refreshToken: refreshToken,
          scopes: scopes,
        ),
      );

      if (result == null || result.accessToken == null) {
        throw Exception(
          'Unable to refresh Google authentication tokens.',
        );
      }

      await _secureStorage.write(
        key: _accessTokenKey,
        value: result.accessToken,
      );

      if (result.idToken != null) {
        await _secureStorage.write(
          key: _idTokenKey,
          value: result.idToken,
        );
      }

      if (result.refreshToken != null) {
        await _secureStorage.write(
          key: _refreshTokenKey,
          value: result.refreshToken,
        );
      }

      final expiry =
          result.accessTokenExpirationDateTime ??
              DateTime.now().add(
                const Duration(minutes: 55),
              );

      await _secureStorage.write(
        key: _expiryKey,
        value: expiry.toIso8601String(),
      );

      _log('Google authentication token refreshed.');

      return result.accessToken;
    } catch (e, stackTrace) {
      _log('Google token refresh failed: $e');
      debugPrintStack(stackTrace: stackTrace);

      await signOutLocal();
      return null;
    }
  }

  // --------------------------------------------------
  // GET ID TOKEN
  // --------------------------------------------------

  static Future<String?> getIdToken() async {
    final String? token =
    await _secureStorage.read(
      key: _idTokenKey,
    );

    _log(
      token != null
          ? 'ID token retrieved.'
          : 'ID token unavailable.',
    );

    return token;
  }

  // --------------------------------------------------
  // GET REFRESH TOKEN
  // --------------------------------------------------

  static Future<String?> getRefreshToken() async {
    final String? token =
    await _secureStorage.read(
      key: _refreshTokenKey,
    );

    _log(
      token != null
          ? 'Refresh token retrieved.'
          : 'Refresh token unavailable.',
    );

    return token;
  }

  // --------------------------------------------------
  // LOGIN STATUS
  // --------------------------------------------------

  static Future<bool> isLoggedIn() async {
    final bool loggedIn =
        await getAccessToken() != null;

    _log('Login status: $loggedIn');

    return loggedIn;
  }

  // --------------------------------------------------
  // LOCAL SIGN-OUT
  // --------------------------------------------------

  static Future<void> signOutLocal() async {
    _log('Clearing locally stored Cognito tokens.');

    await _secureStorage.delete(
      key: _accessTokenKey,
    );

    await _secureStorage.delete(
      key: _idTokenKey,
    );

    await _secureStorage.delete(
      key: _refreshTokenKey,
    );

    await _secureStorage.delete(
      key: _expiryKey,
    );

    await _secureStorage.delete(
      key: _authMethodKey,
    );

    _log('Local Cognito sign-out completed.');
  }
}
