import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:jwt_decoder/jwt_decoder.dart';

import '../config/config.dart';
import 'api_client.dart';
import 'push_service.dart';

/// Result of a token refresh call to your backend.
class AuthTokens {
  const AuthTokens({required this.accessToken, this.refreshToken});

  final String accessToken;
  final String? refreshToken;
}

/// Session handling: JWT tokens are kept encrypted in the Android Keystore
/// (via flutter_secure_storage) and the login state is restored on app start.
class AuthService {
  AuthService._();

  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );
  static const _kAccess = 'access_token';
  static const _kRefresh = 'refresh_token';

  /// UI listens to this (e.g. the Profile page).
  static final ValueNotifier<bool> isLoggedIn = ValueNotifier<bool>(false);

  /// Exchanges a refresh token for new tokens. Returns null if the server
  /// rejected it. Network errors are rethrown so the saved login is kept.
  static Future<AuthTokens?> Function(String refreshToken)? onRefresh =
      _refreshFromServer;

  static String? _accessToken;

  /// Read-only copy of the current access token (for API headers).
  static String? get accessToken => _accessToken;

  /// Display name, filled from the backend (GET /me).
  static final ValueNotifier<String?> userName = ValueNotifier<String?>(null);

  static Future<void>? _restoring;

  /// Concurrent callers share one refresh, so a rotating refresh token is
  /// never used twice.
  static Future<void> restoreSession({bool forceRefresh = false}) =>
      _restoring ??=
          _restore(forceRefresh).whenComplete(() => _restoring = null);

  /// Revokes the session on the server, then clears it on the device.
  static Future<void> logout() async {
    await PushService.unregister();
    try {
      final refresh = await _storage.read(key: _kRefresh);
      await ApiClient.post(
        ApiConfig.logout,
        {'refreshToken': refresh},
        bearerToken: _accessToken,
      );
    } catch (_) {
      // Offline: still log out locally.
    }
    await signOut();
  }

  /// Call once at app start (the splash screen does this).
  static Future<void> _restore(bool forceRefresh) async {
    try {
      final access = await _storage.read(key: _kAccess);
      final refresh = await _storage.read(key: _kRefresh);

      if (!forceRefresh && access != null && _isValid(access)) {
        _accessToken = access;
        isLoggedIn.value = true;
        return;
      }

      if (refresh != null && onRefresh != null) {
        final AuthTokens? tokens;
        try {
          tokens = await onRefresh!(refresh);
        } catch (_) {
          _accessToken = null; // offline: keep the login, retry later
          return;
        }
        if (tokens != null) {
          await signIn(
            accessToken: tokens.accessToken,
            refreshToken: tokens.refreshToken ?? refresh,
          );
          return;
        }
      }

      await signOut();
    } catch (_) {
      // Corrupt or unreadable storage: start logged out.
      _accessToken = null;
      isLoggedIn.value = false;
    }
  }

  /// Logs in against the backend. Returns null on success, otherwise a
  /// user-facing error message. The password is sent only over HTTPS and is
  /// never stored; the server hashes/verifies it (Argon2).
  static Future<String?> login({
    required String email,
    required String password,
  }) async {
    try {
      final res = await ApiClient.post(ApiConfig.login, {
        'email': email,
        'password': password,
      });

      if (res.ok) {
        final access = res.json?['accessToken'];
        final refresh = res.json?['refreshToken'];
        if (access is! String) return 'Unexpected server response.';
        await signIn(
          accessToken: access,
          refreshToken: refresh is String ? refresh : null,
        );
        return null;
      }
      if (res.statusCode == 400 || res.statusCode == 401) {
        return 'Invalid email or password.';
      }
      if (res.statusCode == 429) {
        return 'Too many attempts. Please try again later.';
      }
      return 'Something went wrong. Please try again.';
    } on TimeoutException {
      return 'Connection timed out. Please try again.';
    } catch (_) {
      return 'Could not reach the server. Check your connection.';
    }
  }

  /// Account creation with a JSON body (customers).
  static Future<String?> signup(Map<String, dynamic> body) =>
      _handleSignup(() => ApiClient.post(ApiConfig.signup, body));

  /// Account creation with a photo (professionals), multipart/form-data.
  static Future<String?> signupMultipart(
    Map<String, String> fields, {
    String? filePath,
  }) =>
      _handleSignup(
        () => ApiClient.postMultipart(
          ApiConfig.signup,
          fields,
          filePath: filePath,
        ),
      );

  /// Returns null on success, otherwise a user-facing error message.
  /// If the server returns tokens the user is logged in straight away;
  /// otherwise (e.g. email verification first) they log in manually.
  static Future<String?> _handleSignup(
    Future<ApiResponse> Function() call,
  ) async {
    try {
      final res = await call();
      if (res.ok) {
        final access = res.json?['accessToken'];
        final refresh = res.json?['refreshToken'];
        if (access is String) {
          await signIn(
            accessToken: access,
            refreshToken: refresh is String ? refresh : null,
          );
        }
        return null;
      }
      if (res.statusCode == 409) {
        return 'An account with this email or phone already exists.';
      }
      if (res.statusCode == 400 || res.statusCode == 422) {
        final message = res.json?['message'];
        return message is String
            ? message
            : 'Please check your details and try again.';
      }
      if (res.statusCode == 429) {
        return 'Too many attempts. Please try again later.';
      }
      return 'Something went wrong. Please try again.';
    } on TimeoutException {
      return 'Connection timed out. Please try again.';
    } catch (_) {
      return 'Could not reach the server. Check your connection.';
    }
  }

  static Future<AuthTokens?> _refreshFromServer(String refreshToken) async {
    final res = await ApiClient.post(
      ApiConfig.refresh,
      {'refreshToken': refreshToken},
    );
    if (res.ok) {
      final access = res.json?['accessToken'];
      final refresh = res.json?['refreshToken'];
      if (access is String) {
        return AuthTokens(
          accessToken: access,
          refreshToken: refresh is String ? refresh : null,
        );
      }
      return null;
    }
    if (res.statusCode == 400 || res.statusCode == 401 || res.statusCode == 403) {
      return null; // refresh token rejected -> log out
    }
    throw StateError('Refresh failed: ${res.statusCode}'); // keep saved login
  }

  /// Call after a successful login / signup response from your backend.
  static Future<void> signIn({
    required String accessToken,
    String? refreshToken,
  }) async {
    await _storage.write(key: _kAccess, value: accessToken);
    if (refreshToken != null) {
      await _storage.write(key: _kRefresh, value: refreshToken);
    }
    _accessToken = accessToken;
    isLoggedIn.value = true;
  }

  /// Clears tokens from secure storage and logs the user out.
  static Future<void> signOut() async {
    _accessToken = null;
    userName.value = null;
    isLoggedIn.value = false;
    PushService.forget();
    try {
      await _storage.delete(key: _kAccess);
      await _storage.delete(key: _kRefresh);
    } catch (_) {}
  }

  /// Returns a non-expired access token, refreshing it if needed.
  /// Returns null (and logs out) if the session can no longer be renewed.
  static Future<String?> getValidAccessToken() async {
    final current = _accessToken;
    if (current != null && _isValid(current)) return current;
    await restoreSession();
    return _accessToken;
  }

  static bool _isValid(String token) {
    try {
      // 30 s safety margin so a token does not expire mid-request.
      final expiry = JwtDecoder.getExpirationDate(token);
      return expiry.isAfter(DateTime.now().add(const Duration(seconds: 30)));
    } catch (_) {
      return false; // not a valid JWT
    }
  }
}
