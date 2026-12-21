import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../config/config.dart';

class ApiResponse {
  const ApiResponse(this.statusCode, this.json);

  final int statusCode;
  final Map<String, dynamic>? json;

  bool get ok => statusCode >= 200 && statusCode < 300;
}

/// Thin HTTPS-only client. Paths come from [ApiConfig].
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

  static Map<String, dynamic>? _decode(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return null;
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
    return ApiResponse(response.statusCode, _decode(response.body));
  }

  /// multipart/form-data upload (text fields + one optional image file).
  static Future<ApiResponse> postMultipart(
    String path,
    Map<String, String> fields, {
    String? filePath,
    String fileField = 'photo',
  }) async {
    final request = http.MultipartRequest('POST', _uri(path))
      ..headers['Accept'] = 'application/json'
      ..fields.addAll(fields);

    if (filePath != null) {
      request.files.add(
        await http.MultipartFile.fromPath(
          fileField,
          filePath,
          contentType: _imageType(filePath),
        ),
      );
    }

    final streamed = await request.send().timeout(ApiConfig.uploadTimeout);
    final response = await http.Response.fromStream(streamed);
    return ApiResponse(response.statusCode, _decode(response.body));
  }

  static MediaType _imageType(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.png')) return MediaType('image', 'png');
    if (lower.endsWith('.webp')) return MediaType('image', 'webp');
    return MediaType('image', 'jpeg');
  }
}
