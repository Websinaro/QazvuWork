import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// Cashfree's payment page, inside the app. It never decides whether a bill is
/// paid: the server does, and the screen underneath closes this one.
class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen(this.url, {super.key});

  final Uri url;

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  late final WebViewController _web;
  int _progress = 0;

  @override
  void initState() {
    super.initState();
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
        onNavigationRequest: _route,
      ))
      ..loadRequest(widget.url);
  }

  /// Web pages stay here. UPI and bank app links open in that app.
  NavigationDecision _route(NavigationRequest request) {
    final url = request.url;
    if (url.startsWith('https://') ||
        url.startsWith('about:') ||
        url.startsWith('data:')) {
      return NavigationDecision.navigate;
    }
    if (!url.startsWith('http://')) _openApp(url);
    return NavigationDecision.prevent;
  }

  Future<void> _openApp(String url) async {
    var link = url;
    // Android's intent://…#Intent;scheme=upi;…;end form becomes upi://….
    if (url.startsWith('intent://')) {
      final scheme = RegExp(r';scheme=([^;]+)').firstMatch(url)?.group(1);
      if (scheme != null) {
        link = url
            .split('#Intent')
            .first
            .replaceFirst('intent://', '$scheme://');
      }
    }
    var opened = false;
    try {
      opened = await launchUrl(Uri.parse(link),
          mode: LaunchMode.externalApplication);
    } catch (_) {
      // Reported below.
    }
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'That app is not installed. Choose another way to pay.')));
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        // Back moves within the payment pages first.
        onPopInvokedWithResult: (didPop, _) async {
          if (didPop) return;
          if (await _web.canGoBack()) {
            await _web.goBack();
          } else if (context.mounted) {
            Navigator.of(context).pop();
          }
        },
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Payment'),
            leading: CloseButton(onPressed: () => Navigator.of(context).pop()),
          ),
          body: SafeArea(
            child: Column(
              children: [
                if (_progress < 100)
                  LinearProgressIndicator(value: _progress / 100),
                Expanded(child: WebViewWidget(controller: _web)),
              ],
            ),
          ),
        ),
      );
}
