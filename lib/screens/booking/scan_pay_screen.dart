import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../services/profile_service.dart';
import '../home/home_ui.dart' show HomeColors;
import '../profile/profile_ui.dart' show errorText;
import 'checkout_screen.dart';

/// Customer's screen: scan the worker's payment QR, then pay.
class ScanPayScreen extends StatefulWidget {
  const ScanPayScreen(this.orderId, {super.key});

  final String orderId;

  @override
  State<ScanPayScreen> createState() => _ScanPayScreenState();
}

class _ScanPayScreenState extends State<ScanPayScreen> {
  final _camera = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.normal,
    detectionTimeoutMs: 200,
    autoZoom: true,
  );

  Map<String, dynamic>? _bill; // set once the server accepts a code
  String? _message;
  String? _rejected; // last refused code, so it isn't sent again and again
  DateTime _rejectedAt = DateTime(0);
  bool _checking = false;
  bool _paid = false;
  bool _polling = false;
  Timer? _poll;
  Route<void>? _checkout; // the payment window, while open

  @override
  void dispose() {
    _poll?.cancel();
    _camera.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_checking || _bill != null) return;
    final code = capture.barcodes.firstOrNull?.rawValue;
    if (code == null) return;
    if (code == _rejected &&
        DateTime.now().difference(_rejectedAt) < const Duration(seconds: 3)) {
      return;
    }
    // Wi-Fi, contact, text and other QRs stop here without a server call.
    final uri = Uri.tryParse(code);
    if (uri == null || !(uri.isScheme('https') || uri.isScheme('http'))) {
      _reject(code, 'Not a payment QR.');
      return;
    }
    setState(() {
      _checking = true;
      _message = null;
    });
    try {
      final bill = await ProfileService.scanPayment(widget.orderId, code);
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() => _bill = bill);
      _poll = Timer.periodic(const Duration(seconds: 3), (_) => _checkPaid());
      await _camera.stop();
    } catch (e) {
      if (mounted) _reject(code, errorText(e));
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  void _reject(String code, String message) {
    _rejected = code;
    _rejectedAt = DateTime.now();
    setState(() => _message = message);
  }

  Future<void> _checkPaid() async {
    if (_polling || _paid) return;
    _polling = true;
    try {
      final p = await ProfileService.payment(widget.orderId);
      if (mounted && p['status'] == 'paid') {
        _poll?.cancel();
        setState(() => _paid = true);
        final open = _checkout;
        if (open != null && open.isActive) {
          Navigator.of(context).removeRoute(open);
        }
      }
    } catch (_) {
      // Try again on the next tick.
    } finally {
      _polling = false;
    }
  }

  Future<void> _pay() async {
    final bill = _bill!;
    try {
      if (bill['simulated'] == true) {
        await ProfileService.simulatePaid(widget.orderId);
        await _checkPaid();
        return;
      }
      final uri = Uri.parse(bill['url'] as String);
      if (!uri.isScheme('https')) {
        throw Exception('Could not open the payment page');
      }
      if (_checkout != null) return;
      final route = MaterialPageRoute<void>(builder: (_) => CheckoutScreen(uri));
      _checkout = route;
      await Navigator.of(context).push(route);
      _checkout = null;
      if (mounted) await _checkPaid();
    } catch (e) {
      if (mounted) setState(() => _message = errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Scan to pay'),
          actions: [
            if (_bill == null)
              IconButton(
                tooltip: 'Flashlight',
                onPressed: _camera.toggleTorch,
                icon: const Icon(Icons.flashlight_on_rounded),
              ),
          ],
        ),
        body: _bill == null ? _scanner() : _confirm(),
      );

  Widget _scanner() => LayoutBuilder(
        builder: (context, box) {
          final side = box.biggest.shortestSide * 0.72;
          final window = Rect.fromCenter(
              center: box.biggest.center(Offset.zero),
              width: side,
              height: side);
          return Stack(
            fit: StackFit.expand,
            children: [
              MobileScanner(
                controller: _camera,
                scanWindow: window,
                onDetect: _onDetect,
                errorBuilder: (context, error) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      error.errorCode ==
                              MobileScannerErrorCode.permissionDenied
                          ? 'Allow camera access for QazvuWork in your phone settings, then open this screen again.'
                          : 'The camera could not start. Close this screen and try again.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
              Positioned.fromRect(
                rect: window,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.white, width: 3),
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 20,
                right: 20,
                bottom: 32,
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      _checking
                          ? 'Checking…'
                          : _message ?? "Point at the worker's payment QR",
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      );

  Widget _confirm() {
    final bill = _bill!;
    const big = TextStyle(
        color: HomeColors.navy, fontSize: 34, fontWeight: FontWeight.w800);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(
                _paid ? Icons.check_circle_rounded : Icons.verified_rounded,
                size: 96,
                color: _paid ? HomeColors.green : HomeColors.blue),
            Text('₹${bill['amount']}${_paid ? ' paid' : ''}', style: big),
            const SizedBox(height: 16),
            if (bill['test'] == true)
              const Text('Test payment. No real money moves.',
                  style: TextStyle(color: Colors.deepOrange)),
            if (_message != null) Text(_message!, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _paid ? () => Navigator.of(context).pop() : _pay,
              child: Text(_paid ? 'Done' : 'Pay ₹${bill['amount']}'),
            ),
          ],
        ),
      ),
    );
  }
}
