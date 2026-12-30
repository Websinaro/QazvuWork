import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'auth_service.dart';
import 'backend.dart';
import 'call_service.dart';

class PushService {
  PushService._();

  static final ValueNotifier<int?> openTab = ValueNotifier<int?>(null);

  static bool _ready = false;
  static String? _token;

  static Future<void> init() async {
    try {
      await Firebase.initializeApp();
      _ready = true;
    } catch (_) {
      debugPrint('Push notifications are off: Firebase is not set up.');
      return;
    }
    AuthService.isLoggedIn.addListener(_onAuthChanged);
    FirebaseMessaging.instance.onTokenRefresh.listen(_register);
    FirebaseMessaging.onMessageOpenedApp.listen(_opened);
    // While the app is open, keep the bell badge current.
    FirebaseMessaging.onMessage.listen((_) => Backend.loadUser());
    if (AuthService.isLoggedIn.value) _onAuthChanged();
    final first = await FirebaseMessaging.instance.getInitialMessage();
    if (first != null) _opened(first);
  }

  static Future<void> forget() async {
    _token = null;
    if (_ready) {
      try {
        await FirebaseMessaging.instance.deleteToken();
      } catch (_) {}
    }
  }

  static Future<void> _onAuthChanged() async {
    if (!AuthService.isLoggedIn.value) return;
    try {
      await FirebaseMessaging.instance.requestPermission();
    } catch (_) {}
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) await _register(token);
    } catch (_) {
    }
  }

  static Future<void> _register(String token) async {
    _token = token;
    if (!AuthService.isLoggedIn.value) return;
    try {
      await Backend.call('/devices', method: 'POST', body: {'token': token});
    } catch (_) {
    }
  }

  static Future<void> unregister() async {
    final token = _token;
    if (!_ready || token == null) return;
    try {
      await Backend.call('/devices/remove',
          method: 'POST', body: {'token': token});
    } catch (_) {
    }
  }

  /// Home tab that a notification of this type belongs to.
  static int? tabFor(String type) => switch (type) {
        'message' || 'call' => 1,
        'booking' => 2,
        'review' => 3,
        _ => null,
      };

  static void _opened(RemoteMessage message) {
    final tab = tabFor('${message.data['type']}');
    if (tab == null) return;
    if (!CallService.inCall) {
      CallService.navigatorKey.currentState?.popUntil((r) => r.isFirst);
    }
    openTab.value = tab;
  }
}
