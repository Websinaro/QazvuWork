import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../services/api_client.dart';

class ApiImage extends StatefulWidget {
  const ApiImage(this.url, {super.key, this.width, this.height});

  final String url;
  final double? width, height;

  @override
  State<ApiImage> createState() => _ApiImageState();
}

class _ApiImageState extends State<ApiImage> {
  static final Map<String, Uint8List> _cache = {};

  Future<Uint8List>? _bytes;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(ApiImage old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) _load();
  }

  void _load() {
    final url = widget.url;
    _bytes = url.startsWith('/media/') ? _fetch(url) : null;
  }

  static Future<Uint8List> _fetch(String url) async {
    final cached = _cache[url];
    if (cached != null) return cached;
    final data = await ApiClient.bytes(url);
    if (_cache.length >= 24) _cache.remove(_cache.keys.first);
    return _cache[url] = data;
  }

  Widget _placeholder(Widget child) => Container(
        width: widget.width,
        height: widget.height,
        color: const Color(0xFFE9EEF8),
        alignment: Alignment.center,
        child: child,
      );

  Widget _broken() => _placeholder(const Icon(Icons.broken_image_outlined));

  @override
  Widget build(BuildContext context) {
    if (widget.url.startsWith('https://')) {
      return Image.network(
        widget.url,
        width: widget.width,
        height: widget.height,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _broken(),
      );
    }
    if (_bytes == null) return _broken();
    return FutureBuilder<Uint8List>(
      future: _bytes,
      builder: (context, snap) {
        if (snap.hasError) return _broken();
        final data = snap.data;
        if (data == null) {
          return _placeholder(const CircularProgressIndicator(strokeWidth: 2));
        }
        return Image.memory(
          data,
          width: widget.width,
          height: widget.height,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => _broken(),
        );
      },
    );
  }
}
