const String appName = "QazvuWork";

/// Backend settings. Change the base URL per build with:
///   flutter build apk --dart-define=API_BASE_URL=https://api.yourdomain.com
class ApiConfig {
  ApiConfig._();

  /// PLACEHOLDER: replace with your real backend (must be https).
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://api.example.com',
  );

  // Endpoint paths, appended to [baseUrl].
  static const String login = '/auth/login';
  static const String signup = '/auth/signup';
  static const String refresh = '/auth/refresh';
  static const String logout = '/auth/logout';
  static const String forgotPassword = '/auth/forgot-password';

  static const Duration timeout = Duration(seconds: 15);
  static const Duration uploadTimeout = Duration(seconds: 45);
}
