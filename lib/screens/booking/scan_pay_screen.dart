import 'dart:async';

import 'package:flutter/material.dart';
import 'package:websinaro_qr_plugin/websinaro_qr_plugin.dart';

import '../../services/location_service.dart';
import '../../services/payment_code.dart';
import '../../services/profile_service.dart';
import '../home/home_ui.dart' show HomeColors;
import '../profile/profile_ui.dart' show errorText;
import 'checkout_screen.dart';

class ScanPayScreen extends StatefulWidget {
  const ScanPayScreen({super.key});

  @override
  State<ScanPayScreen> createState() => _ScanPayScreenState();
}

class _ScanPayScreenState extends State<ScanPayScreen> {
  final _scanner = QrScannerController();
  StreamSubscription<QrResult>? _results;
  late final AppLifecycleListener _lifecycle;

  bool _viewReady = false;
  bool _busy = false;
  bool _starting = false;
  bool _asked = false;
  bool _denied = false;
  bool _torch = false;
  String? _message;
  String? _cameraError;

  @override
  void initState() {
    super.initState();
    _results = _scanner.results.listen(_onResult, onError: (Object _) {});
    _lifecycle = AppLifecycleListener(
      onHide: _pause,
      onShow: _start,
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _results?.cancel();
    _scanner.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (!_viewReady || _busy || _starting || !mounted) return;
    _starting = true;
    try {
      var allowed = await _scanner.hasCameraPermission();
      if (!allowed && !_asked) {
        _asked = true;
        allowed = await _scanner.requestCameraPermission();
      }
      if (!mounted) return;
      setState(() {
        _denied = !allowed;
        _cameraError = null;
        _torch = false;
      });
      if (!allowed) return;
      await _scanner.start(
          config: const QrConfig(duplicateTimeoutMs: 3000));
    } on QrError catch (_) {
      if (mounted) {
        setState(() => _cameraError = 'The camera could not be started.');
      }
    } finally {
      _starting = false;
    }
  }

  Future<void> _pause() async {
    try {
      await _scanner.stop();
    } on QrError catch (_) {}
  }

  Future<void> _onResult(QrResult result) async {
    if (_busy || !mounted) return;
    final token = paymentToken(result.rawValue);
    if (token == null) {
      setState(() => _message = 'Only QazvuWork payment codes can be scanned.');
      return;
    }
    _busy = true;
    setState(() => _message = 'Checking the code…');
    await _pause();
    try {
      final payment = await ProfileService.scanPayment(token);
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
          builder: (_) => CheckoutScreen(payment)));
    } catch (e) {
      if (!mounted) return;
      setState(() => _message = errorText(e));
      _busy = false;
      await _start();
    }
  }

  Future<void> _toggleTorch() async {
    try {
      await _scanner.setTorch(!_torch);
      if (mounted) setState(() => _torch = !_torch);
    } on QrError catch (_) {}
  }

  Future<void> _flip() async {
    try {
      await _scanner.switchCamera();
      if (mounted) setState(() => _torch = false);
    } on QrError catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final problem = _denied
        ? 'Allow camera access to scan the payment code.'
        : _cameraError;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Scan to pay'),
        actions: [
          IconButton(
            tooltip: 'Torch',
            onPressed: _toggleTorch,
            icon: Icon(_torch
                ? Icons.flash_on_rounded
                : Icons.flash_off_rounded),
          ),
          IconButton(
            tooltip: 'Switch camera',
            onPressed: _flip,
            icon: const Icon(Icons.cameraswitch_rounded),
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          QrScannerPreview(onPlatformViewCreated: (_) {
            _viewReady = true;
            _start();
          }),
          if (problem == null)
            IgnorePointer(
              child: Center(
                child: Container(
                  width: 250,
                  height: 250,
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.white, width: 3),
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
              ),
            )
          else
            ColoredBox(
              color: Colors.black87,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(problem,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white)),
                      const SizedBox(height: 14),
                      FilledButton(
                        onPressed: _denied
                            ? LocationService.openAppSettings
                            : _start,
                        child:
                            Text(_denied ? 'Open settings' : 'Try again'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              child: Container(
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  _message ??
                      "Point the camera at the payment code on your worker's phone.",
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: HomeColors.navy),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
