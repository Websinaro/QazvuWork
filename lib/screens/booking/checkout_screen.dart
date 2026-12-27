import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../services/profile_service.dart';
import '../home/home_ui.dart' show HomeColors;
import '../profile/profile_ui.dart' show toast;

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen(this.payment, {super.key});

  final Map<String, dynamic> payment;

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  static const _native = MethodChannel('qazvuwork/call');
  static const _appSchemes = {
    'upi', 'intent', 'tez', 'gpay', 'phonepe', 'paytmmp', 'bhim', 'credpay',
  };

  late final WebViewController _web;
  Timer? _poll;
  bool _checking = false;
  bool _paid = false;
  bool _loading = true;
  bool _failed = false;

  String get _orderId => widget.payment['orderId'] as String;

  @override
  void initState() {
    super.initState();
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: _onNavigation,
        onPageFinished: (_) {
          if (mounted) setState(() => _loading = false);
          _check();
        },
        onWebResourceError: (e) {
          if ((e.isForMainFrame ?? false) && mounted) {
            setState(() {
              _loading = false;
              _failed = true;
            });
          }
        },
      ));
    _open();
    _poll = Timer.periodic(const Duration(seconds: 3), (_) => _check());
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  void _open() {
    final url = Uri.tryParse(widget.payment['url'] as String? ?? '');
    if (url == null || url.scheme != 'https') {
      _loading = false;
      _failed = true;
      return;
    }
    _web.loadRequest(url);
  }

  Future<NavigationDecision> _onNavigation(NavigationRequest request) async {
    final scheme = Uri.tryParse(request.url)?.scheme;
    if (scheme == 'https' || request.url == 'about:blank') {
      return NavigationDecision.navigate;
    }
    if (_appSchemes.contains(scheme)) {
      var opened = false;
      try {
        opened = await _native.invokeMethod<bool>(
                'openPaymentApp', {'url': request.url}) ??
            false;
      } catch (_) {}
      if (!opened && mounted) {
        toast(context, 'No app on this phone can open that payment option.');
      }
    }
    return NavigationDecision.prevent;
  }

  Future<void> _check() async {
    if (_checking || _paid) return;
    _checking = true;
    try {
      final p = await ProfileService.payment(_orderId);
      if (mounted && p['status'] == 'paid') {
        _poll?.cancel();
        setState(() => _paid = true);
      }
    } catch (_) {
    } finally {
      _checking = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.payment;
    return Scaffold(
      appBar: AppBar(title: Text(_paid ? 'Paid' : 'Pay ₹${p['amount']}')),
      body: SafeArea(
        child: _paid
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.check_circle_rounded,
                        size: 110, color: HomeColors.green),
                    Text('₹${p['amount']} paid',
                        style: const TextStyle(
                            color: HomeColors.navy,
                            fontSize: 30,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 20),
                    FilledButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Done')),
                  ],
                ),
              )
            : Column(
                children: [
                  ListTile(
                    title: Text('${p['service']} · ${p['workerName'] ?? ''}'),
                    subtitle: Text(p['test'] == true
                        ? 'Test payment. No real money moves.'
                        : 'Check the amount before you pay.'),
                  ),
                  if (_loading) const LinearProgressIndicator(),
                  Expanded(
                    child: _failed
                        ? Center(
                            child: FilledButton(
                              onPressed: () => setState(() {
                                _failed = false;
                                _loading = true;
                                _open();
                              }),
                              child: const Text('Try again'),
                            ),
                          )
                        : WebViewWidget(controller: _web),
                  ),
                ],
              ),
      ),
    );
  }
}
