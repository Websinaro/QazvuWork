import 'dart:math';

import '../config/config.dart';
import '../models/connection.dart';
import 'backend.dart';

class ConnectService {
  ConnectService._();

  static Future<({List<Connection> current, List<Connection> previous})>
      connections() async {
    final j = await Backend.call(ApiConfig.connections);
    List<Connection> list(String key) => (j[key] as List)
        .cast<Map<String, dynamic>>()
        .map(Connection.fromJson)
        .toList();
    return (current: list('current'), previous: list('previous'));
  }

  static Future<List<ChatMessage>> messages(String bookingId) async =>
      Backend.items(await Backend.call(
              '${ApiConfig.connections}/${Uri.encodeComponent(bookingId)}/messages'))
          .map(ChatMessage.fromJson)
          .toList();

  static Future<Map<String, dynamic>> callConfig() =>
      Backend.call(ApiConfig.callConfig);

  /// Random id for a message or call.
  static String newId() {
    final r = Random.secure();
    return List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0'))
        .join();
  }
}
