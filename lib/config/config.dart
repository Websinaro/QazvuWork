const String appName = "QazvuWork";

/// Backend settings. Change the base URL per build with:
///   flutter build apk --dart-define=API_BASE_URL=https://api.yourdomain.com
class ApiConfig {
  ApiConfig._();

  /// Set at build time; there is deliberately no default server.
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://qazvuworkbackendorginal.onrender.com',
    
  );

  /// Optional: base64 of your CA certificate (PEM). When set, only servers
  /// signed by it are trusted (certificate pinning).
  static const String pinnedCa = String.fromEnvironment('API_CA_PEM_B64');

  /// Separate tune server (call tones, timed call start). Empty turns it off:
  ///   --dart-define=TUNE_BASE_URL=https://tunes.yourdomain.com
  static const String tuneBaseUrl = String.fromEnvironment('TUNE_BASE_URL');

  // Endpoint paths, appended to [baseUrl].
  static const String login = '/auth/login';
  static const String signup = '/auth/signup';
  static const String refresh = '/auth/refresh';
  static const String logout = '/auth/logout';
  static const String forgotPassword = '/auth/forgot-password';

  static const String me = '/me';
  static const String services = '/services';
  static const String nearbyWorkers = '/workers/nearby';
  static const String banner = '/home/banner';
  static const String unread = '/notifications/unread-count';
  static const String terms = '/terms';
  static const String connections = '/connections';
  static const String callConfig = '/calls/config';
  static const String socket = '/ws';

  static const Duration timeout = Duration(seconds: 15);
  static const Duration uploadTimeout = Duration(seconds: 45);
}
