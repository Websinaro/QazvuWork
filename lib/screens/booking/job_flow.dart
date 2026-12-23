import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/profile_models.dart';
import '../../services/location_service.dart';
import '../../services/profile_service.dart';
import '../home/home_ui.dart' show HomeColors;
import '../profile/profile_ui.dart' show errorText, toast;
import 'payment_screen.dart';

/// Accepts a request, noting where the worker is for the travel charge.
Future<void> acceptJob(BuildContext context, String id) async {
  final here = await LocationService.detect();
  await ProfileService.accept(id, lat: here.latitude, lng: here.longitude);
  if (!here.ok && context.mounted) {
    toast(context,
        'Accepted. Location unavailable, so enter the distance when billing.');
  }
}

/// Asks for the customer's code. True when the server accepts it.
Future<bool> askCompletionCode(BuildContext context, String id) async {
  final ok = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _CodeDialog(id),
  );
  return ok == true;
}

class _CodeDialog extends StatefulWidget {
  const _CodeDialog(this.id);

  final String id;

  @override
  State<_CodeDialog> createState() => _CodeDialogState();
}

class _CodeDialogState extends State<_CodeDialog> {
  String _code = '';
  String? _error;
  bool _sending = false;

  Future<void> _verify() async {
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ProfileService.verifyOtp(widget.id, _code);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = errorText(e);
          _sending = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text("Enter customer's code"),
        content: TextField(
          autofocus: true,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          maxLength: 4,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: const TextStyle(fontSize: 30, letterSpacing: 12),
          onChanged: (v) => setState(() => _code = v),
          decoration: InputDecoration(errorText: _error, errorMaxLines: 3),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: _code.length == 4 && !_sending ? _verify : null,
              child: const Text('Verify')),
        ],
      );
}

/// Travel charge in whole rupees. Must match the server.
int travelCharge(double km, int ratePer10Km) =>
    (km * ratePer10Km / 10).round();

class _Part {
  final name = TextEditingController();
  final price = TextEditingController();

  void dispose() {
    name.dispose();
    price.dispose();
  }
}

/// The worker's bill. The server recalculates every amount.
class BillScreen extends StatefulWidget {
  const BillScreen(this.order, {super.key});

  final Order order;

  @override
  State<BillScreen> createState() => _BillScreenState();
}

class _BillScreenState extends State<BillScreen> {
  late final _labour =
      TextEditingController(text: widget.order.price?.toString() ?? '');
  final _km = TextEditingController();
  final _other = TextEditingController();
  final _otherNote = TextEditingController();
  final List<_Part> _parts = [];
  bool _sending = false;
  String? _error;

  int get _rate => widget.order.ratePer10Km ?? 18;
  double? get _autoKm => widget.order.distanceKm;
  double get _distance => _autoKm ?? double.tryParse(_km.text) ?? 0;

  int _rupees(TextEditingController c) => int.tryParse(c.text) ?? 0;

  int get _total =>
      _rupees(_labour) +
      _parts.fold<int>(0, (sum, p) => sum + _rupees(p.price)) +
      _rupees(_other) +
      travelCharge(_distance, _rate);

  @override
  void dispose() {
    for (final c in [_labour, _km, _other, _otherNote]) {
      c.dispose();
    }
    for (final p in _parts) {
      p.dispose();
    }
    super.dispose();
  }

  Future<void> _send() async {
    if (_parts.any(
        (p) => p.name.text.trim().isEmpty || int.tryParse(p.price.text) == null)) {
      setState(() => _error = 'Give every part a name and price, or remove it.');
      return;
    }
    if (_autoKm == null && double.tryParse(_km.text) == null) {
      setState(() => _error = 'Enter the distance travelled (0 if none).');
      return;
    }
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text("Send a bill of ₹$_total? It can't be changed later."),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Check again')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Send')),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ProfileService.submitBill(
        widget.order.id,
        labour: _rupees(_labour),
        parts: [
          for (final p in _parts)
            {'name': p.name.text.trim(), 'price': _rupees(p.price)}
        ],
        other: _rupees(_other),
        otherNote: _otherNote.text.trim(),
        distanceKm: _autoKm == null ? _distance : null,
      );
      // Straight on to the payment QR.
      if (mounted) {
        Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
            builder: (_) => PaymentScreen(widget.order.id)));
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = errorText(e);
          _sending = false;
        });
      }
    }
  }

  Widget _amount(TextEditingController c, String label) => TextField(
        controller: c,
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(5),
        ],
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
            labelText: label,
            prefixText: '₹ ',
            border: const OutlineInputBorder()),
      );

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 14);
    return Scaffold(
      appBar: AppBar(title: const Text('Bill details')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (_autoKm != null)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.route_rounded),
              title: Text('$_autoKm km (straight line)'),
              subtitle: const Text('From where you accepted to the customer'),
            )
          else
            TextField(
              controller: _km,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                  labelText: 'Distance travelled (km)',
                  border: OutlineInputBorder()),
            ),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
                'Travel charge: ₹${travelCharge(_distance, _rate)} '
                '(₹$_rate per 10 km)',
                style: const TextStyle(color: HomeColors.muted)),
          ),
          gap,
          _amount(_labour, 'Working charge'),
          gap,
          for (final p in _parts)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: p.name,
                      maxLength: 60,
                      decoration: const InputDecoration(
                          labelText: 'Part',
                          counterText: '',
                          border: OutlineInputBorder()),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(flex: 2, child: _amount(p.price, 'Price')),
                  IconButton(
                    tooltip: 'Remove part',
                    onPressed: () {
                      setState(() => _parts.remove(p));
                      WidgetsBinding.instance
                          .addPostFrameCallback((_) => p.dispose());
                    },
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
          if (_parts.length < 20)
            TextButton.icon(
              onPressed: () => setState(() => _parts.add(_Part())),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add a part you bought'),
            ),
          gap,
          _amount(_other, 'Other charge (optional)'),
          gap,
          TextField(
            controller: _otherNote,
            maxLength: 100,
            decoration: const InputDecoration(
                labelText: 'What is the other charge for?',
                border: OutlineInputBorder()),
          ),
          if (_error != null)
            Text(_error!,
                style:
                    TextStyle(color: Theme.of(context).colorScheme.error)),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: HomeColors.blue,
                minimumSize: const Size.fromHeight(50)),
            onPressed: _sending || _total <= 0 ? null : _send,
            child: Text(
                _sending ? 'Sending…' : 'Verify and send bill · ₹$_total'),
          ),
        ),
      ),
    );
  }
}
