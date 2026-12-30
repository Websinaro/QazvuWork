import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Bookmarked workers, kept on this phone.
class SavedWorkers {
  SavedWorkers._();

  static const _storage = FlutterSecureStorage();
  static const _key = 'saved_workers';

  static Future<List<Map<String, dynamic>>> all() async {
    try {
      final raw = await _storage.read(key: _key);
      if (raw == null) return [];
      return (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
    } catch (_) {
      return [];
    }
  }

  static Future<bool> has(String id) async =>
      (await all()).any((w) => w['id'] == id);

  /// Returns true when the worker is saved after the call.
  static Future<bool> toggle(String id, String name, String trade) async {
    final list = await all();
    final saved = list.any((w) => w['id'] == id);
    saved
        ? list.removeWhere((w) => w['id'] == id)
        : list.add({'id': id, 'name': name, 'trade': trade});
    await _storage.write(key: _key, value: jsonEncode(list));
    return !saved;
  }
}
