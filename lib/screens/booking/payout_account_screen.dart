import 'package:flutter/material.dart';

import '../../services/profile_service.dart';
import '../home/home_ui.dart' show HomeColors;
import '../profile/profile_ui.dart' show errorText, toast;

/// Where the worker's share is settled. Details go to the server, which
/// registers them with Cashfree; nothing is saved on the phone.
class PayoutAccountScreen extends StatefulWidget {
  const PayoutAccountScreen({super.key});

  @override
  State<PayoutAccountScreen> createState() => _PayoutAccountScreenState();
}

class _PayoutAccountScreenState extends State<PayoutAccountScreen> {
  final _name = TextEditingController();
  final _pan = TextEditingController();
  final _upi = TextEditingController();
  final _account = TextEditingController();
  final _ifsc = TextEditingController();
  bool _useUpi = true;
  bool _busy = false;
  String? _current;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [_name, _pan, _upi, _account, _ifsc]) {
      c.dispose();
    }
    super.dispose();
  }

  String _describe(Map<String, dynamic> a) => a['status'] == 'NONE'
      ? 'Not set up yet'
      : '${a['method']} ending ${a['last4']}: ${a['status']}';

  Future<void> _load() async {
    try {
      final a = await ProfileService.payoutAccount();
      if (mounted) setState(() => _current = _describe(a));
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    }
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final a = await ProfileService.savePayoutAccount({
        'name': _name.text.trim(),
        'pan': _pan.text.trim().toUpperCase(),
        if (_useUpi) 'upi': _upi.text.trim(),
        if (!_useUpi) 'accountNumber': _account.text.trim(),
        if (!_useUpi) 'ifsc': _ifsc.text.trim().toUpperCase(),
      });
      if (!mounted) return;
      setState(() {
        _current = _describe(a);
        _busy = false;
      });
      if (a['status'] == 'ACTIVE') {
        toast(context, 'Payout account is active');
        Navigator.of(context).pop();
      } else {
        toast(context, 'Saved. Verification can take up to a day.');
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = errorText(e);
          _busy = false;
        });
      }
    }
  }

  Widget _field(TextEditingController c, String label,
          [TextInputType? keyboard]) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextField(
          controller: c,
          keyboardType: keyboard,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(
              labelText: label, border: const OutlineInputBorder()),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Payout details')),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(_current ?? 'Checking…',
                style: const TextStyle(
                    color: HomeColors.navy, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            _field(_name, 'Name as on bank account'),
            _field(_pan, 'PAN'),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: true, label: Text('UPI ID')),
                ButtonSegment(value: false, label: Text('Bank account')),
              ],
              selected: {_useUpi},
              onSelectionChanged: (s) => setState(() => _useUpi = s.first),
            ),
            const SizedBox(height: 14),
            if (_useUpi)
              _field(_upi, 'UPI ID', TextInputType.emailAddress)
            else ...[
              _field(_account, 'Account number', TextInputType.number),
              _field(_ifsc, 'IFSC'),
            ],
            if (_error != null)
              Text(_error!,
                  style:
                      TextStyle(color: Theme.of(context).colorScheme.error)),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(_busy ? 'Saving…' : 'Save'),
            ),
          ],
        ),
      );
}
