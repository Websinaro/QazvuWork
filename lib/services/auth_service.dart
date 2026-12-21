import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:jwt_decoder/jwt_decoder.dart';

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

  /// Set this once your backend exists: exchange a refresh token for new
  /// tokens. Return null if the refresh token was rejected.
  static Future<AuthTokens?> Function(String refreshToken)? onRefresh;

  static String? _accessToken;

  /// Read-only copy of the current access token (for API headers).
  static String? get accessToken => _accessToken;

  /// Call once at app start (the splash screen does this).
  static Future<void> restoreSession() async {
    try {
      final access = await _storage.read(key: _kAccess);
      final refresh = await _storage.read(key: _kRefresh);

      if (access != null && _isValid(access)) {
        _accessToken = access;
        isLoggedIn.value = true;
        return;
      }

      if (refresh != null && _isValid(refresh) && onRefresh != null) {
        final tokens = await onRefresh!(refresh);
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
    isLoggedIn.value = false;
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
