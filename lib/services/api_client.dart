import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/config.dart';

class ApiResponse {
  const ApiResponse(this.statusCode, this.json);

  final int statusCode;
  final Map<String, dynamic>? json;

  bool get ok => statusCode >= 200 && statusCode < 300;
}

/// Thin HTTPS-only JSON client. Paths come from [ApiConfig].
/// Never logs request bodies (they contain passwords / tokens).
class ApiClient {
  ApiClient._();

  static Uri _uri(String path) {
    final base = Uri.parse(ApiConfig.baseUrl);
    // Release builds must use TLS. Plain http is allowed only in debug.
    if (base.scheme != 'https' && !kDebugMode) {
      throw StateError('API base URL must use HTTPS');
    }
    final prefix = base.path.replaceAll(RegExp(r'/+$'), '');
    return base.replace(path: '$prefix$path');
  }

  static Future<ApiResponse> post(
    String path,
    Map<String, dynamic> body, {
    String? bearerToken,
  }) async {
    final response = await http
        .post(
          _uri(path),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            if (bearerToken != null) 'Authorization': 'Bearer $bearerToken',
          },
          body: jsonEncode(body),
        )
        .timeout(ApiConfig.timeout);

    Map<String, dynamic>? json;
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) json = decoded;
    } catch (_) {}
    return ApiResponse(response.statusCode, json);
  }
}
