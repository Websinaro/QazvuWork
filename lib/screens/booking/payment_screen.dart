import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../services/backend.dart';
import '../../services/profile_service.dart';
import '../home/home_ui.dart' show HomeColors;
import '../profile/profile_ui.dart' show errorText;
import 'payout_account_screen.dart';

/// Worker's screen: the QR the customer scans, then the payment result.
class PaymentScreen extends StatefulWidget {
  const PaymentScreen(this.orderId, {super.key});

  final String orderId;

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  Map<String, dynamic>? _payment;
  Uint8List? _qr;
  String? _error;
  bool _needsAccount = false;
  bool _busy = false;
  Timer? _poll;

  bool get _paid => _payment?['status'] == 'paid';

  @override
  void initState() {
    super.initState();
    _create();
    _poll = Timer.periodic(const Duration(seconds: 4), (_) => _check());
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  void _show(Map<String, dynamic> p) {
    final qr = p['qr'] as String?;
    if (qr != null) {
      try {
        _qr = UriData.parse(qr.startsWith('data:')
                ? qr
                : 'data:image/png;base64,$qr')
            .contentAsBytes();
      } on FormatException {
        _qr = null;
      }
    }
    _payment = {...?_payment, ...p};
    if (_paid) _poll?.cancel();
  }

  Future<void> _create() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _needsAccount = false;
    });
    try {
      final p = await ProfileService.createPayment(widget.orderId);
      if (mounted) setState(() => _show(p));
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = errorText(e);
          _needsAccount = e is ApiError && e.status == 428;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _check() async {
    if (_busy || _payment == null || _paid) return;
    _busy = true;
    try {
      final p = await ProfileService.payment(widget.orderId);
      if (mounted) setState(() => _show(p));
    } catch (_) {
      // Try again on the next tick.
    } finally {
      _busy = false;
    }
  }

  Future<void> _setUpAccount() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => const PayoutAccountScreen()));
    if (mounted) await _create();
  }

  @override
  Widget build(BuildContext context) {
    final p = _payment;
    const big = TextStyle(
        color: HomeColors.navy, fontSize: 34, fontWeight: FontWeight.w800);
    const muted = TextStyle(color: HomeColors.muted, height: 1.5);
    return Scaffold(
      appBar: AppBar(title: const Text('Collect payment')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              if (p == null && _error == null) ...[
                const CircularProgressIndicator(),
                const SizedBox(height: 14),
                const Text('Creating the QR code…', style: muted),
              ],
              if (_error != null && p == null) ...[
                Text(_error!, textAlign: TextAlign.center),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: _needsAccount ? _setUpAccount : _create,
                  child: Text(
                      _needsAccount ? 'Add payout details' : 'Try again'),
                ),
              ],
              if (p != null && _paid) ...[
                const Icon(Icons.check_circle_rounded,
                    size: 110, color: HomeColors.green),
                Text('₹${p['amount']} paid', style: big),
                if (p['workerAmount'] != null)
                  Text('Your share: ₹${p['workerAmount']}', style: muted),
                const SizedBox(height: 20),
                FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Done')),
              ],
              if (p != null && !_paid) ...[
                Text('₹${p['amount']}', style: big),
                const Text('Ask the customer to tap "Scan to pay" in QazvuWork',
                    textAlign: TextAlign.center, style: muted),
                const SizedBox(height: 16),
                if (p['code'] is String)
                  Container(
                    color: Colors.white,
                    padding: const EdgeInsets.all(12),
                    child: QrImageView(
                        data: p['code'] as String,
                        size: 260,
                        backgroundColor: Colors.white),
                  )
                else if (_qr != null)
                  Container(
                    color: Colors.white,
                    padding: const EdgeInsets.all(12),
                    child: Image.memory(_qr!,
                        width: 260, height: 260, fit: BoxFit.contain),
                  )
                else if (p['url'] != null)
                  SelectableText(
                      '${p['simulated'] == true ? 'TEST MODE, no real payment\n' : ''}${p['url']}',
                      textAlign: TextAlign.center),
                const SizedBox(height: 16),
                if (p['test'] == true)
                  const Text('Test payment. No real money moves.',
                      style: TextStyle(color: Colors.deepOrange)),
                Text(
                    'You get ₹${p['workerAmount']} · '
                    'QazvuWork commission ₹${p['commission']}',
                    textAlign: TextAlign.center,
                    style: muted),
                const SizedBox(height: 14),
                const Text('Waiting for payment…', style: muted),
                const SizedBox(height: 6),
                const LinearProgressIndicator(),
                TextButton(
                    onPressed: _create,
                    child: const Text('QR expired? Refresh')),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
