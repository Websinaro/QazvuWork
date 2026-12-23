import 'package:flutter/material.dart';

import '../../models/profile_models.dart';
import '../../models/worker.dart';
import '../../services/backend.dart';
import '../../services/connect_service.dart';
import '../../services/profile_service.dart';
import '../profile/profile_ui.dart';
import '../profile/user/addresses_page.dart';
import 'home_ui.dart' show HomeColors, requireLogin, showComingSoon;

const _orange = Color(0xFFFF8A3D);
const _muted = TextStyle(color: HomeColors.muted, fontSize: 13.5, height: 1.45);
const _heading = TextStyle(
    color: HomeColors.navy, fontSize: 17, fontWeight: FontWeight.w800);

String? _https(Object? v) =>
    v is String && v.startsWith('https://') ? v : null;

/// Extra fields from GET /workers/{id}. All optional.
class _Info {
  _Info.fromJson(Map<String, dynamic> j)
      : about = j['about'] as String?,
        area = j['area'] as String?,
        price = (j['price'] as num?)?.toInt(),
        jobsDone = (j['jobsDone'] as num?)?.toInt(),
        gallery = [
          for (final v in (j['gallery'] as List? ?? const []))
            if (_https(v) != null) v as String
        ];

  final String? about, area;
  final int? price, jobsDone;
  final List<String> gallery;
}

/// Opens the booking sheet, then shows the Booking tab once booked.
/// [beforeOpenTab] closes any page that sits above the tabs.
Future<void> bookWorker(
  BuildContext context,
  Worker worker,
  ValueChanged<int> onOpenTab, {
  VoidCallback? beforeOpenTab,
}) async {
  if (!requireLogin(context)) return;
  final booked = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    useRootNavigator: true,
    builder: (_) => _BookingSheet(worker),
  );
  if (booked != true || !context.mounted) return;
  toast(context, 'Booking sent to ${worker.name}');
  beforeOpenTab?.call();
  onOpenTab(2);
}

class WorkerScreen extends StatefulWidget {
  const WorkerScreen(
      {super.key, required this.worker, required this.onOpenTab});

  final Worker worker;
  final ValueChanged<int> onOpenTab;

  @override
  State<WorkerScreen> createState() => _WorkerScreenState();
}

class _WorkerScreenState extends State<WorkerScreen> {
  _Info? _info;
  bool _failed = false;

  Worker get w => widget.worker;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final info = _Info.fromJson(await Backend.worker(w.id));
      if (mounted) setState(() => _info = info);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _openTab(int tab) {
    Navigator.of(context).pop();
    widget.onOpenTab(tab);
  }

  /// Chat opens only after a booking is accepted.
  Future<void> _message() async {
    if (!requireLogin(context)) return;
    await guarded(context, () async {
      final c = await ConnectService.connections();
      if (!mounted) return;
      final connected = [...c.current, ...c.previous]
          .any((x) => x.isWorker && x.canConnect && x.name == w.name);
      if (connected) {
        _openTab(1);
      } else {
        toast(context, 'You can message after the worker accepts a booking.');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final info = _info;
    final photoHeight = MediaQuery.sizeOf(context).height * 0.4;
    final jobs = info?.jobsDone ?? 0;
    final where = [
      if (info?.area != null) info!.area!,
      if (w.distanceLabel != null) w.distanceLabel!,
    ].join(' · ');

    return Scaffold(
      backgroundColor: Colors.white,
      body: SingleChildScrollView(
        child: Column(
          children: [
            Stack(
              children: [
                _Photo(worker: w, height: photoHeight),
                SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _SquareButton(Icons.arrow_back_rounded, 'Back',
                            () => Navigator.of(context).pop()),
                        _SquareButton(
                            Icons.bookmark_border_rounded,
                            'Save worker',
                            () => showComingSoon(context, 'Saved workers')),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(w.name,
                                style: const TextStyle(
                                    color: HomeColors.navy,
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800)),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                  color: _orange,
                                  borderRadius: BorderRadius.circular(8)),
                              child: Text(w.trade,
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700)),
                            ),
                          ],
                        ),
                      ),
                      if (w.rating > 0) ...[
                        const Icon(Icons.star_rounded,
                            color: Color(0xFFF5B400), size: 20),
                        Text(' ${w.rating}${jobs > 0 ? ' ($jobs jobs)' : ''}',
                            style: _muted),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (where.isNotEmpty)
                    Row(
                      children: [
                        const Icon(Icons.location_on_outlined,
                            size: 17, color: HomeColors.muted),
                        const SizedBox(width: 4),
                        Expanded(child: Text(where, style: _muted)),
                      ],
                    ),
                  const SizedBox(height: 8),
                  if (info?.price != null)
                    Text.rich(TextSpan(children: [
                      TextSpan(text: '₹${info!.price}', style: _heading),
                      const TextSpan(text: '  (per visit)', style: _muted),
                    ])),
                  if (!w.available)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text('Busy right now. Booking is unavailable.',
                          style: TextStyle(color: _orange)),
                    ),
                  if (info == null && !_failed)
                    const Padding(
                      padding: EdgeInsets.only(top: 30),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  if (_failed)
                    TextButton.icon(
                      onPressed: _load,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text("Couldn't load details. Tap to retry."),
                    ),
                  if (info?.about != null) ...[
                    const SizedBox(height: 22),
                    const Text('About Me', style: _heading),
                    const SizedBox(height: 8),
                    Text(info!.about!, style: _muted),
                  ],
                  if (info != null && info.gallery.isNotEmpty) ...[
                    const SizedBox(height: 22),
                    const Text('Gallery', style: _heading),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 100,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: info.gallery.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 10),
                        itemBuilder: (_, i) => ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Image.network(
                            info.gallery[i],
                            width: 100,
                            height: 100,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const SizedBox(
                                width: 100,
                                child: Icon(Icons.broken_image_outlined,
                                    color: HomeColors.muted)),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                      foregroundColor: HomeColors.navy,
                      minimumSize: const Size.fromHeight(50)),
                  onPressed: _message,
                  icon: const Icon(Icons.chat_bubble_outline_rounded),
                  label: const Text('Message'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                      backgroundColor: HomeColors.blue,
                      minimumSize: const Size.fromHeight(50)),
                  onPressed: w.available
                      ? () => bookWorker(context, w, widget.onOpenTab,
                          beforeOpenTab: () => Navigator.of(context).pop())
                      : null,
                  icon: const Icon(Icons.event_available_rounded),
                  label: const Text('Book a service'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Photo extends StatelessWidget {
  const _Photo({required this.worker, required this.height});

  final Worker worker;
  final double height;

  @override
  Widget build(BuildContext context) {
    final url = worker.photoUrl;
    final initials = Center(
      child: CircleAvatar(
        radius: 64,
        backgroundColor: HomeColors.blue,
        child: Text(worker.initials,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 40,
                fontWeight: FontWeight.w800)),
      ),
    );
    return Container(
      height: height,
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFCFE0FF), Color(0xFFF3EEF8)],
        ),
      ),
      child: url == null
          ? initials
          : Image.network(url,
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              errorBuilder: (_, __, ___) => initials),
    );
  }
}

class _SquareButton extends StatelessWidget {
  const _SquareButton(this.icon, this.label, this.onTap);

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: IconButton(
          tooltip: label,
          onPressed: onTap,
          icon: Icon(icon, color: HomeColors.navy),
        ),
      );
}

/// Date, time and address, then sends the request. The server sets the price.
class _BookingSheet extends StatefulWidget {
  const _BookingSheet(this.worker);

  final Worker worker;

  @override
  State<_BookingSheet> createState() => _BookingSheetState();
}

class _BookingSheetState extends State<_BookingSheet> {
  List<Address>? _addresses;
  String? _addressId;
  DateTime? _date;
  TimeOfDay? _time;
  String? _error;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _loadAddresses();
  }

  Future<void> _loadAddresses() async {
    try {
      final list = await ProfileService.addresses();
      if (!mounted) return;
      setState(() {
        _addresses = list;
        _error = null;
        if (list.isNotEmpty && !list.any((a) => a.id == _addressId)) {
          _addressId =
              list.firstWhere((a) => a.isDefault, orElse: () => list.first).id;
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

  Future<void> _send() async {
    final d = _date!, t = _time!;
    final at = DateTime(d.year, d.month, d.day, t.hour, t.minute);
    if (!at.isAfter(DateTime.now())) {
      setState(() => _error = 'Choose a time in the future.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await Backend.createBooking(
          workerId: widget.worker.id, addressId: _addressId!, at: at);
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
    final ready =
        _date != null && _time != null && _addressId != null && !_sending;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Book ${widget.worker.name}', style: _heading),
            const SizedBox(height: 12),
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
            const SizedBox(height: 12),
            if (addresses == null && _error == null)
              const Center(child: CircularProgressIndicator()),
            if (addresses == null && _error != null)
              TextButton(
                  onPressed: _loadAddresses, child: const Text('Retry')),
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
                selected: a.id == _addressId,
                onTap: () => setState(() => _addressId = a.id),
              ),
            if (addresses != null)
              TextButton.icon(
                onPressed: _addAddress,
                icon: const Icon(Icons.add_location_alt_rounded),
                label: const Text('Add or edit addresses'),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(_error!,
                    style: TextStyle(
                        color: Theme.of(context).colorScheme.error)),
              ),
            FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: HomeColors.blue,
                  minimumSize: const Size.fromHeight(50)),
              onPressed: ready ? _send : null,
              child: Text(_sending ? 'Sending…' : 'Confirm booking'),
            ),
          ],
        ),
      ),
    );
  }
}
