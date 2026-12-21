import '../config/config.dart';
import '../models/service_category.dart';
import '../models/worker.dart';
import 'api_client.dart';
import 'auth_service.dart';
import 'location_service.dart';
import 'notification_center.dart';

/// All app data comes through here. Failures throw, so screens can show a
/// retry state. No sample data is ever substituted.
class Backend {
  Backend._();

  /// Last loaded service list (used by search).
  static List<ServiceCategory> cachedServices = const [];

  static Future<Map<String, dynamic>> _call(
    String path, {
    String method = 'GET',
    Map<String, dynamic>? body,
    Map<String, String>? query,
  }) async {
    Future<ApiResponse> run() async => ApiClient.send(method, path,
        body: body,
        query: query,
        bearerToken: await AuthService.getValidAccessToken());

    var res = await run();
    if (res.statusCode == 401 && AuthService.isLoggedIn.value) {
      await AuthService.restoreSession(forceRefresh: true);
      res = await run();
    }
    final json = res.json;
    if (!res.ok || json == null) {
      throw StateError('Request failed: ${res.statusCode}');
    }
    return json;
  }

  static List<Map<String, dynamic>> _items(Map<String, dynamic> json) =>
      (json['items'] as List).cast<Map<String, dynamic>>();

  static Future<List<ServiceCategory>> services() async => cachedServices =
      _items(await _call(ApiConfig.services))
          .map(ServiceCategory.fromJson)
          .toList();

  /// POST keeps the customer's coordinates out of URLs and access logs.
  static Future<List<Worker>> nearbyWorkers() async {
    final loc = await LocationService.detect()
        .timeout(const Duration(seconds: 10))
        .catchError((_) => const LocationResult(LocationStatus.error));
    final json = await _call(ApiConfig.nearbyWorkers, method: 'POST', body: {
      if (loc.ok) 'latitude': loc.latitude,
      if (loc.ok) 'longitude': loc.longitude,
    });
    return _items(json).map(Worker.fromJson).toList();
  }

  static Future<Map<String, dynamic>> banner() => _call(ApiConfig.banner);

  /// Name and unread badge for a logged-in user.
  static Future<void> loadUser() async {
    if (!AuthService.isLoggedIn.value) {
      NotificationCenter.unreadCount.value = 0;
      return;
    }
    try {
      final me = await _call(ApiConfig.me);
      final unread = await _call(ApiConfig.unread);
      AuthService.userName.value = me['name'] as String?;
      NotificationCenter.unreadCount.value = unread['count'] as int;
    } catch (_) {
      // The header falls back to "Welcome back".
    }
  }

  /// [role] is 'customer' or 'professional'.
  static Future<({String version, String text})> terms(String role) async {
    final j = await _call(ApiConfig.terms, query: {'role': role});
    return (version: j['version'] as String, text: j['text'] as String);
  }
}
