import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../models/profile_models.dart';
import '../../models/worker.dart';
import '../../services/backend.dart';
import '../../services/profile_service.dart';
import '../home/home_ui.dart' show HomeColors;
import '../profile/profile_ui.dart' show errorText;
import '../profile/user/addresses_page.dart';
import 'location_screen.dart';

const _heading = TextStyle(
    color: HomeColors.navy, fontSize: 16, fontWeight: FontWeight.w800);

/// Problem, urgency, time, address and exact spot. Pops true once booked.
/// The server sets the price.
class BookingFormScreen extends StatefulWidget {
  const BookingFormScreen(this.worker, {super.key});

  final Worker worker;

  @override
  State<BookingFormScreen> createState() => _BookingFormScreenState();
}

class _BookingFormScreenState extends State<BookingFormScreen> {
  final _issue = TextEditingController();
  final _landmark = TextEditingController();
  List<Address>? _addresses;
  String? _addressId;
  LatLng? _spot;
  DateTime? _date;
  TimeOfDay? _time;
  bool _emergency = false;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadAddresses();
  }

  @override
  void dispose() {
    _issue.dispose();
    _landmark.dispose();
    super.dispose();
  }

  Future<void> _loadAddresses() async {
    try {
      final list = await ProfileService.addresses();
      if (!mounted) return;
      setState(() {
        _addresses = list;
        _error = null;
        if (!list.any((a) => a.id == _addressId)) {
          _addressId = list.isEmpty
              ? null
              : list
                  .firstWhere((a) => a.isDefault, orElse: () => list.first)
                  .id;
        }
      });
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    }
  }

  Future<void> _addAddress() async {
    await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const AddressesPage()));
    if (mounted) await _loadAddresses();
  }

  Future<void> _pickSpot() async {
    FocusScope.of(context).unfocus();
    final spot = await Navigator.of(context).push<LatLng>(MaterialPageRoute(
        builder: (_) => LocationScreen(initial: _spot)));
    if (spot != null && mounted) setState(() => _spot = spot);
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 60)),
    );
    if (d != null && mounted) setState(() => _date = d);
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(
      context: context,
      initialTime: _time ?? const TimeOfDay(hour: 10, minute: 0),
    );
    if (t != null && mounted) setState(() => _time = t);
  }

  /// What still has to be filled in, or null when ready.
  String? get _missing {
    if (_issue.text.trim().isEmpty) return 'Describe the problem';
    if (!_emergency && (_date == null || _time == null)) {
      return 'Pick a date and time';
    }
    if (_addressId == null) return 'Add an address';
    if (_spot == null) return 'Set the exact location';
    return null;
  }

  Future<void> _send() async {
    var at = DateTime.now();
    if (!_emergency) {
      final d = _date!, t = _time!;
      at = DateTime(d.year, d.month, d.day, t.hour, t.minute);
      if (!at.isAfter(DateTime.now())) {
        setState(() => _error = 'Choose a time in the future.');
        return;
      }
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await Backend.createBooking(
        workerId: widget.worker.id,
        addressId: _addressId!,
        at: at,
        issue: _issue.text.trim(),
        emergency: _emergency,
        lat: _spot!.latitude,
        lng: _spot!.longitude,
        landmark: _landmark.text.trim(),
      );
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
  Widget build(BuildContext context) {
    final addresses = _addresses;
    final missing = _missing;
    return Scaffold(
      appBar: AppBar(title: Text('Book ${widget.worker.name}')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        children: [
          const Text("What's the problem?", style: _heading),
          const SizedBox(height: 8),
          TextField(
            controller: _issue,
            maxLength: 500,
            minLines: 3,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
                hintText: 'Kitchen tap is leaking since morning',
                border: OutlineInputBorder()),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('This is an emergency'),
            subtitle: const Text('Asks the worker to come as soon as possible'),
            value: _emergency,
            onChanged: (v) => setState(() => _emergency = v),
          ),
          if (_emergency)
            const Text(
                'The worker still has to accept. If anyone is in danger, '
                'call 112 first.',
                style: TextStyle(color: Colors.red))
          else ...[
            const SizedBox(height: 8),
            const Text('When?', style: _heading),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.event_rounded),
                    label: Text(_date == null
                        ? 'Pick date'
                        : MaterialLocalizations.of(context)
                            .formatMediumDate(_date!)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickTime,
                    icon: const Icon(Icons.schedule_rounded),
                    label: Text(_time?.format(context) ?? 'Pick time'),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 20),
          const Text('Where?', style: _heading),
          if (addresses == null && _error == null)
            const Center(child: CircularProgressIndicator()),
          if (addresses == null && _error != null)
            TextButton(onPressed: _loadAddresses, child: const Text('Retry')),
          for (final a in addresses ?? const <Address>[])
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                a.id == _addressId
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: HomeColors.blue,
              ),
              title: Text(a.label),
              subtitle: Text('${a.line1}, ${a.city} ${a.pincode}'),
              onTap: () => setState(() => _addressId = a.id),
            ),
          if (addresses != null)
            TextButton.icon(
              onPressed: _addAddress,
              icon: const Icon(Icons.add_location_alt_rounded),
              label: const Text('Add or edit addresses'),
            ),
          OutlinedButton.icon(
            onPressed: _pickSpot,
            icon: Icon(_spot == null
                ? Icons.my_location_rounded
                : Icons.check_circle_rounded),
            label: Text(_spot == null
                ? 'Set exact location on map'
                : 'Location set. Tap to change'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _landmark,
            maxLength: 100,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
                labelText: 'Landmark or floor (optional)',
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
            onPressed: missing == null && !_sending ? _send : null,
            child: Text(_sending ? 'Sending…' : missing ?? 'Confirm booking'),
          ),
        ),
      ),
    );
  }
}
