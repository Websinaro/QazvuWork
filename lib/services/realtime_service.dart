import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../config/config.dart';
import 'api_client.dart';
import 'auth_service.dart';

/// One secure WebSocket for chat and call signalling. Open while logged in,
/// reconnects by itself. Never logs frames.
class RealtimeService {
  RealtimeService._();

  static final ValueNotifier<bool> connected = ValueNotifier<bool>(false);

  /// Bookings with messages the user has not opened yet.
  static final ValueNotifier<Set<String>> unread =
      ValueNotifier<Set<String>>(<String>{});

  /// Booking whose chat is on screen.
  static String? openChat;

  /// Call in progress, sent with every auth so the server can reattach it.
  static String? Function()? activeCallId;

  static Map<String, dynamic> _auth(String token) => {
        'type': 'auth',
        'token': token,
        if (activeCallId?.call() case final String id) 'callId': id,
      };

  static final _events = StreamController<Map<String, dynamic>>.broadcast();
  static Stream<Map<String, dynamic>> get events => _events.stream;

  static WebSocket? _socket;
  static Timer? _retry;
  static Timer? _reauth;
  static String? _sentToken;
  static bool _connecting = false;
  static int _attempt = 0;
  static int _session = 0; // bumps on logout so stale work is dropped

  static void init() {
    AuthService.isLoggedIn.addListener(_onAuthChanged);
    _onAuthChanged();
  }

  static void _onAuthChanged() {
    if (AuthService.isLoggedIn.value) {
      _connect();
    } else {
      _session++;
      _retry?.cancel();
      _reauth?.cancel();
      _socket?.close();
      _socket = null;
      _connecting = false;
      connected.value = false;
      unread.value = <String>{};
    }
  }

  static Future<void> _connect() async {
    if (_connecting || _socket != null || !AuthService.isLoggedIn.value) return;
    _connecting = true;
    _retry?.cancel();
    final session = _session;
    try {
      final token = await AuthService.getValidAccessToken();
      if (token == null) throw StateError('no token');
      final socket = await WebSocket.connect(
        ApiClient.socketUrl(ApiConfig.socket),
        customClient: ApiClient.newHttpClient(),
      ).timeout(ApiConfig.timeout);
      if (session != _session) {
        socket.close();
        return;
      }
      socket.pingInterval = const Duration(seconds: 20);
      _socket = socket;
      _sentToken = token;
      socket.add(jsonEncode(_auth(token)));
      socket.listen(
        _onData,
        onDone: () => _onClosed(socket),
        onError: (_) => _onClosed(socket),
        cancelOnError: true,
      );
      _reauth?.cancel();
      _reauth = Timer.periodic(const Duration(seconds: 10), (_) => _renew());
    } catch (_) {
      if (session == _session) _scheduleRetry();
    } finally {
      if (session == _session) _connecting = false;
    }
  }

  /// Sends the new access token after it has been renewed.
  static Future<void> _renew() async {
    final token = await AuthService.getValidAccessToken();
    if (token != null && token != _sentToken && send(_auth(token))) {
      _sentToken = token;
    }
  }

  static void _onData(dynamic data) {
    if (data is! String) return;
    try {
      final j = jsonDecode(data);
      if (j is! Map<String, dynamic>) return;
      if (j['type'] == 'ready') {
        _attempt = 0;
        connected.value = true;
      }
      if (j['type'] == 'message') {
        final id = j['bookingId'] as String;
        final m = j['message'] as Map<String, dynamic>;
        if (m['mine'] != true && id != openChat) {
          unread.value = {...unread.value, id};
        }
      }
      _events.add(j);
    } catch (_) {
      // Ignore malformed frames.
    }
  }

  static void markRead(String bookingId) {
    if (unread.value.contains(bookingId)) {
      unread.value = {...unread.value}..remove(bookingId);
    }
  }

  static void _onClosed(WebSocket socket) {
    if (_socket != socket) return;
    final expired = socket.closeCode == 4001;
    _socket = null;
    _reauth?.cancel();
    connected.value = false;
    _events.add({'type': 'closed'});
    if (expired) {
      AuthService.restoreSession(forceRefresh: true).whenComplete(_scheduleRetry);
    } else {
      _scheduleRetry();
    }
  }

  static void _scheduleRetry() {
    _retry?.cancel();
    if (!AuthService.isLoggedIn.value) return;
    final seconds = min(30, 1 << min(_attempt++, 5));
    // Random share of the wait, so phones do not all reconnect at once.
    final ms = seconds * 500 + Random().nextInt(seconds * 500 + 1);
    _retry = Timer(Duration(milliseconds: ms), _connect);
  }

  /// False when there is no live connection.
  static bool send(Map<String, dynamic> frame) {
    final socket = _socket;
    if (socket == null || socket.readyState != WebSocket.open) return false;
    socket.add(jsonEncode(frame));
    return true;
  }
}
