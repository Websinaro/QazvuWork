import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

import 'auth_service.dart';
import 'profile_service.dart';
import 'realtime_service.dart';

class TrackingService {
  TrackingService._();

  static final ValueNotifier<String?> problem = ValueNotifier<String?>(null);

  static const _native = MethodChannel('qazvuwork/call');

  static final Set<String> _bookings = {};
  static StreamSubscription<Position>? _positions;
  static bool _syncing = false;
  static bool _again = false;
  static bool _asked = false;
  static AppLifecycleListener? _lifecycle;

  static void init() {
    RealtimeService.events.listen((e) {
      if (e['type'] == 'booking' || e['type'] == 'ready') sync();
    });
    AuthService.isLoggedIn.addListener(() {
      if (!AuthService.isLoggedIn.value) {
        _asked = false;
        _bookings.clear();
        problem.value = null;
        _stop();
      }
    });
    _lifecycle ??= AppLifecycleListener(onResume: sync);
  }

  static Future<void> sync() async {
    if (_syncing) {
      _again = true;
      return;
    }
    _syncing = true;
    try {
      do {
        _again = false;
        if (!AuthService.isLoggedIn.value) break;
        final orders = await ProfileService.orders();
        if (!AuthService.isLoggedIn.value) break;
        _bookings
          ..clear()
          ..addAll(orders
              .where((o) =>
                  o.asWorker &&
                  o.status == 'accepted' &&
                  o.trackingEnabled == true)
              .map((o) => o.id));
        if (_bookings.isEmpty) {
          problem.value = null;
          await _stop();
        } else if (_positions == null) {
          await _start();
        }
      } while (_again);
    } catch (_) {
    } finally {
      _syncing = false;
    }
  }

  static Future<void> _start() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        problem.value = 'Turn on location so the customer can see you.';
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied && !_asked) {
        _asked = true;
        permission = await Geolocator.requestPermission();
      }
      if (permission != LocationPermission.always &&
          permission != LocationPermission.whileInUse) {
        problem.value = 'Allow location access so the customer can see you.';
        return;
      }
      if (_bookings.isEmpty || !AuthService.isLoggedIn.value) return;
      await _keepAlive(true);
      if (_bookings.isEmpty || !AuthService.isLoggedIn.value) {
        await _keepAlive(false);
        return;
      }
      _positions = Geolocator.getPositionStream(
        locationSettings: AndroidSettings(
          accuracy: LocationAccuracy.high,
          intervalDuration: const Duration(seconds: 5),
          foregroundNotificationConfig: const ForegroundNotificationConfig(
            notificationTitle: 'QazvuWork',
            notificationText: 'Sharing your location with your customer.',
            notificationChannelName: 'Location sharing',
            enableWakeLock: true,
            setOngoing: true,
          ),
        ),
      ).listen(_send, onError: (Object _) {
        problem.value = 'Location stopped. Check that it is still turned on.';
        _stop();
      });
      problem.value = null;
    } catch (_) {
      problem.value = 'Could not share your location. Reopen the app to retry.';
      await _stop();
      await _keepAlive(false);
    }
  }

  static void _send(Position p) {
    for (final id in _bookings) {
      RealtimeService.send({
        'type': 'location',
        'bookingId': id,
        'lat': p.latitude,
        'lng': p.longitude,
        'heading': p.heading,
        'accuracy': p.accuracy,
      });
    }
  }

  static Future<void> _stop() async {
    final positions = _positions;
    if (positions == null) return;
    _positions = null;
    await positions.cancel();
    await _keepAlive(false);
  }

  static Future<void> _keepAlive(bool on) async {
    try {
      await _native.invokeMethod<void>('tracking', {'on': on});
    } catch (_) {
    }
  }
}
