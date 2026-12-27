import 'dart:async';
import 'dart:convert';

import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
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

  static final http.Client _client = _createClient();

  static http.Client _createClient() => IOClient(newHttpClient());

  /// Same pinning rules for HTTPS and the WebSocket.
  static HttpClient newHttpClient() {
    SecurityContext? context;
    if (ApiConfig.pinnedCa.isNotEmpty) {
      context = SecurityContext(withTrustedRoots: false)
        ..setTrustedCertificatesBytes(base64Decode(ApiConfig.pinnedCa));
    }
    return HttpClient(context: context)..connectionTimeout = ApiConfig.timeout;
  }

  /// wss:// address of the realtime endpoint (never plain ws://).
  static String socketUrl(String path) =>
      _uri(path).replace(scheme: 'wss').toString();

  static Uri _uri(String path) {
    final base = Uri.parse(ApiConfig.baseUrl);
    if (base.scheme != 'https' || base.host.isEmpty) {
      throw StateError('API_BASE_URL must be an https URL');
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
  }) =>
      send('POST', path, body: body, bearerToken: bearerToken);

  /// Redirects are not followed, so credentials never leave the API host.
  static Future<ApiResponse> send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? query,
    String? bearerToken,
  }) async {
    var uri = _uri(path);
    if (query != null) uri = uri.replace(queryParameters: query);
    final request = http.Request(method, uri)
      ..followRedirects = false
      ..followRedirects = false
      ..headers['Accept'] = 'application/json';
    if (bearerToken != null) {
      request.headers['Authorization'] = 'Bearer $bearerToken';
    }
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    final response = await _client
        .send(request)
        .then(http.Response.fromStream)
        .timeout(ApiConfig.timeout);
    return ApiResponse(response.statusCode, _decode(response.body));
  }

  /// multipart/form-data upload (text fields + one optional image file).
  static Future<ApiResponse> postMultipart(
    String path,
    Map<String, String> fields, {
    String? filePath,
    String fileField = 'photo',
    String? bearerToken,
  }) async {
    final request = http.MultipartRequest('POST', _uri(path))
      ..followRedirects = false
      ..headers['Accept'] = 'application/json'
      ..fields.addAll(fields);
    if (bearerToken != null) {
      request.headers['Authorization'] = 'Bearer $bearerToken';
    }

    if (filePath != null) {
      request.files.add(
        await http.MultipartFile.fromPath(
          fileField,
          filePath,
          contentType: _imageType(filePath),
        ),
      );
    }

    final streamed = await _client.send(request).timeout(ApiConfig.uploadTimeout);
    final response = await http.Response.fromStream(streamed);
    return ApiResponse(response.statusCode, _decode(response.body));
  }

  static Future<Uint8List> bytes(String path) async {
    final response =
        await _client.get(_uri(path)).timeout(ApiConfig.uploadTimeout);
    if (response.statusCode != 200) {
      throw StateError('Image failed: ${response.statusCode}');
    }
    return response.bodyBytes;
  }

  static MediaType _imageType(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.png')) return MediaType('image', 'png');
    if (lower.endsWith('.webp')) return MediaType('image', 'webp');
    return MediaType('image', 'jpeg');
  }
}
