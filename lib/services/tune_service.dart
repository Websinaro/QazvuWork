import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

import '../config/config.dart';
import 'api_client.dart';
import 'auth_service.dart';

/// When a call may start. [retryAfter] set means: not now.
class CallSlot {
  const CallSlot({this.wait = Duration.zero, this.ticket, this.retryAfter});

  final Duration wait;
  final String? ticket;
  final Duration? retryAfter;
}

/// Call tones and timed call start, from the separate tune server.
/// Everything fails soft: if that server is down, calls work without it.
class TuneService {
  TuneService._();

  static const _native = MethodChannel('qazvuwork/call');
  static final http.Client _client = IOClient(ApiClient.newHttpClient());
  static final Map<String, String> _files = {}; // tune name -> local path
  static Future<void>? _syncing;

  static bool get enabled => ApiConfig.tuneBaseUrl.startsWith('https://');

  static Uri _uri(String path) => Uri.parse('${ApiConfig.tuneBaseUrl}$path');

  /// Downloads any new tunes. Cheap when nothing changed.
  static Future<void> sync() => enabled
      ? _syncing ??= _sync().whenComplete(() => _syncing = null)
      : Future.value();

  static Future<void> _sync() async {
    try {
      final dir = await _native.invokeMethod<String>('tuneDir');
      final saved = File('$dir/manifest.json');
      String manifest;
      try {
        final res = await _client
            .get(_uri('/v1/tunes/manifest'))
            .timeout(ApiConfig.timeout);
        if (res.statusCode != 200) throw const HttpException('manifest');
        manifest = res.body;
        await saved.writeAsString(manifest);
      } catch (_) {
        manifest = await saved.readAsString(); // offline: last known list
      }
      final languages =
          (jsonDecode(manifest) as Map<String, dynamic>)['languages'] as Map;
      final code = PlatformDispatcher.instance.locale.languageCode;
      final tunes = <String, dynamic>{
        ...languages['en'] as Map,
        ...?languages[code] as Map?,
      };
      for (final entry in tunes.entries) {
        final info = entry.value as Map;
        final url = info['url'] as String;
        final file = File('$dir/${url.split('/').last}');
        if (!await file.exists()) {
          final res =
              await _client.get(_uri(url)).timeout(ApiConfig.timeout);
          if (res.statusCode != 200 ||
              sha256.convert(res.bodyBytes).toString() != info['sha256']) {
            continue;
          }
          // Rename so a half written file is never played.
          final part = File('${file.path}.part');
          await part.writeAsBytes(res.bodyBytes, flush: true);
          await part.rename(file.path);
        }
        _files[entry.key] = file.path;
      }
    } catch (_) {} // no tunes this time
  }

  static Future<void> play(String name, {bool loop = false}) async {
    final path = _files[name];
    if (path == null) return;
    try {
      await _native
          .invokeMethod<void>('playTune', {'path': path, 'loop': loop});
    } catch (_) {}
  }

  static Future<void> stop() async {
    try {
      await _native.invokeMethod<void>('stopTune');
    } catch (_) {}
  }

  /// Asks when this call may start. Starts at once if the server can't answer.
  static Future<CallSlot> admit(String bookingId) async {
    if (!enabled) return const CallSlot();
    try {
      final token = await AuthService.getValidAccessToken();
      final res = await _client
          .post(_uri('/v1/admission'),
              headers: {
                'Authorization': 'Bearer $token',
                'Content-Type': 'application/json',
              },
              body: jsonEncode({'bookingId': bookingId}))
          .timeout(const Duration(seconds: 3));
      if (res.statusCode != 200) return const CallSlot();
      final j = jsonDecode(res.body) as Map<String, dynamic>;
      if (j['status'] == 'reject') {
        return CallSlot(
            retryAfter: Duration(
                milliseconds: (j['retryAfterMs'] as num?)?.toInt() ?? 10000));
      }
      return CallSlot(
        wait: Duration(milliseconds: (j['waitMs'] as num?)?.toInt() ?? 0),
        ticket: j['ticket'] as String?,
      );
    } catch (_) {
      return const CallSlot();
    }
  }
}
