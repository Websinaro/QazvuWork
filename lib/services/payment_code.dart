import '../config/config.dart';

String? paymentToken(String scanned, {String baseUrl = ApiConfig.baseUrl}) {
  if (scanned.length > 300) return null;
  final code = Uri.tryParse(scanned);
  final server = Uri.tryParse(baseUrl);
  if (code == null || server == null) return null;
  if (code.scheme != 'https' ||
      code.host != server.host ||
      code.port != server.port ||
      code.userInfo.isNotEmpty ||
      code.hasQuery ||
      code.hasFragment) {
    return null;
  }
  final path = code.pathSegments;
  if (path.length != 2 || path.first != 'pay') return null;
  return RegExp(r'^[A-Za-z0-9_-]{24}$').hasMatch(path.last) ? path.last : null;
}
