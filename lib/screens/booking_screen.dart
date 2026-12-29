import 'dart:async';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../components/auth_widgets.dart' show AuthColors;
import '../models/profile_models.dart';
import '../services/auth_service.dart';
import '../services/location_service.dart';
import '../services/profile_service.dart';
import '../services/realtime_service.dart';
import '../services/tracking_service.dart';
import '../theme/background_linear_gradient.dart';
import 'booking/review_dialog.dart';
import 'booking/job_flow.dart';
import 'booking/location_screen.dart';
import 'booking/payment_screen.dart';
import 'booking/payout_account_screen.dart';
import 'booking/scan_pay_screen.dart';
import 'booking/track_screen.dart';
import 'home/home_ui.dart';
import 'profile/profile_ui.dart';

/// Booking tab: live bookings first, previous work below.
/// Hosted inside [HomeScreen]'s Scaffold, so it has no Scaffold of its own.
class BookingScreen extends StatelessWidget {
  const BookingScreen({super.key, required this.onOpenTab});

  final ValueChanged<int> onOpenTab;

  /// Which section a worker sees. Set true after they book someone.
  static bool showMyBookings = false;

  @override
  Widget build(BuildContext context) {
    return PastelBackground(
      child: SafeArea(
        bottom: false,
        child: ValueListenableBuilder<bool>(
          valueListenable: AuthService.isLoggedIn,
          builder: (context, loggedIn, _) => loggedIn
              ? _BookingList(onOpenTab: onOpenTab)
              : Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const EmptyState(Icons.calendar_month_rounded,
                          'Log in to see your bookings'),
                      FilledButton(
                        onPressed: () => requireLogin(context),
                        child: const Text('Log in'),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

class _BookingList extends StatefulWidget {
  const _BookingList({required this.onOpenTab});

  final ValueChanged<int> onOpenTab;

  @override
  State<_BookingList> createState() => _BookingListState();
}

class _BookingListState extends State<_BookingList>
    with WidgetsBindingObserver {
  List<Order>? _orders;
  bool _failed = false;
  bool _loading = false;
  bool _again = false; // an update arrived while loading
  final Set<String> _busy = {}; // bookings with an action in progress
  StreamSubscription<Map<String, dynamic>>? _sub;
  Timer? _poll;
  bool _isWorker = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sub = RealtimeService.events.listen((e) {
      // 'ready' means reconnected: fetch anything missed.
      if (e['type'] == 'booking' || e['type'] == 'ready') _load();
    });
    // Fallback for servers that do not push booking updates.
    _poll = Timer.periodic(const Duration(seconds: 20), (_) {
      final state = WidgetsBinding.instance.lifecycleState;
      final visible = ModalRoute.of(context)?.isCurrent ?? true;
      if (visible && (state == null || state == AppLifecycleState.resumed)) {
        _load();
      }
    });
    _load();
    _loadRole();
  }

  Future<void> _loadRole() async {
    try {
      final p = await ProfileService.profile();
      if (mounted) setState(() => _isWorker = p.isWorker);
    } catch (_) {
      // Sections still appear once a customer booking is loaded.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sub?.cancel();
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    if (_loading) {
      _again = true;
      return;
    }
    _loading = true;
    do {
      _again = false;
      try {
        final orders = await ProfileService.orders();
        if (!mounted) return;
        setState(() {
          _orders = orders;
          _failed = false;
        });
      } catch (_) {
        if (!mounted) return;
        setState(() => _failed = true);
      }
    } while (_again);
    _loading = false;
  }

  Future<void> _act(Order o, Future<void> Function() action,
      {String? confirm}) async {
    if (confirm != null && !await confirmDialog(context, confirm)) return;
    if (!mounted || _busy.contains(o.id)) return;
    setState(() => _busy.add(o.id));
    await guarded(context, action);
    if (!mounted) return;
    // Reload even after a failure: the other side may have changed it.
    await _load();
    if (mounted) setState(() => _busy.remove(o.id));
  }

  Future<void> _openBill(Order o) async {
    await Navigator.of(context, rootNavigator: true)
        .push(MaterialPageRoute<void>(builder: (_) => BillScreen(o)));
    if (mounted) await _load();
  }

  Future<void> _openPayment(Order o) async {
    await Navigator.of(context, rootNavigator: true)
        .push(MaterialPageRoute<void>(builder: (_) => PaymentScreen(o.id)));
    if (mounted) await _load();
  }

  Future<void> _scanToPay(Order o) async {
    await Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(builder: (_) => ScanPayScreen(o.id)));
    if (mounted) await _load();
  }

  Future<void> _rate(Order o) async {
    if (await askReview(context, o) && mounted) await _load();
  }

  /// Code from the customer first, then the bill.
  Future<void> _enterCode(Order o) async {
    if (!await askCompletionCode(context, o.id) || !mounted) {
      if (mounted) await _load();
      return;
    }
    // Fetch again: the distance comes with the billing stage.
    try {
      final orders = await ProfileService.orders();
      if (!mounted) return;
      setState(() => _orders = orders);
      await _openBill(orders.firstWhere((x) => x.id == o.id));
    } catch (e) {
      if (mounted) toast(context, errorText(e));
    }
  }

  Future<void> _finish(Order o) async {
    await _act(o, () => ProfileService.finishJob(o.id),
        confirm: 'Is the work finished? The customer will get a code.');
    if (!mounted) return;
    for (final x in _orders ?? const <Order>[]) {
      if (x.id == o.id && x.stage == 'otp') {
        await _enterCode(x);
        return;
      }
    }
  }

  /// A rejection stays on top for a day so the customer notices it.
  bool _isLive(Order o) {
    if (o.paymentStatus == 'due') return true;
    if (o.status == 'pending' || o.status == 'accepted') return true;
    // So does a new bill, on both sides.
    final at = o.bill != null ? o.completedAt : o.cancelledAt;
    return (o.bill != null || (o.rejected && !o.asWorker)) &&
        at != null &&
        DateTime.now().difference(at) < const Duration(hours: 24);
  }

  Future<void> _needMoreDays(Order o) async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      helpText: 'Next visit date',
      initialDate: now.add(const Duration(days: 1)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 60)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
        context: context,
        helpText: 'Next visit time',
        initialTime: const TimeOfDay(hour: 10, minute: 0));
    if (time == null || !mounted) return;
    var note = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Why more days?'),
        content: TextField(
          maxLength: 200,
          maxLines: 2,
          onChanged: (v) => note = v,
          decoration: const InputDecoration(hintText: 'Optional'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Send')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final next =
        DateTime(date.year, date.month, date.day, time.hour, time.minute);
    await _act(
        o,
        () => ProfileService.setStage(o.id, 'more_days',
            nextVisit: next, note: note.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final orders = _orders;
    final all = orders ?? const <Order>[];
    final sections = _isWorker || all.any((o) => o.asWorker);
    final mine = BookingScreen.showMyBookings;
    final shown =
        sections ? all.where((o) => o.asWorker != mine).toList() : all;
    final requests =
        all.where((o) => o.asWorker && o.status == 'pending').length;
    final live = shown.where(_isLive).toList()
      ..sort((a, b) {
        if (a.emergency != b.emergency) return a.emergency ? -1 : 1;
        int rank(Order o) => switch (o.status) {
              'accepted' => 0,
              'pending' => 1,
              _ => 2,
            };
        final r = rank(a) - rank(b);
        if (r != 0) return r;
        return (a.scheduledAt ?? DateTime(9999))
            .compareTo(b.scheduledAt ?? DateTime(9999));
      });
    final previous = shown.where((o) => !_isLive(o)).toList();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        // Bottom space keeps content clear of the floating nav bar.
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 130),
        children: [
          const Text('Booking',
              style: TextStyle(
                  color: HomeColors.navy,
                  fontSize: 28,
                  fontWeight: FontWeight.w800)),
          const SizedBox(height: 20),
          if (sections) ...[
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: false,
                  label: Text(requests > 0
                      ? 'My customers ($requests)'
                      : 'My customers'),
                ),
                const ButtonSegment(value: true, label: Text('My bookings')),
              ],
              selected: {mine},
              onSelectionChanged: (s) =>
                  setState(() => BookingScreen.showMyBookings = s.first),
            ),
            const SizedBox(height: 18),
          ],
          if (sections && !mine)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => Navigator.of(context, rootNavigator: true)
                    .push(MaterialPageRoute<void>(
                        builder: (_) => const PayoutAccountScreen())),
                icon: const Icon(Icons.account_balance_wallet_rounded),
                label: const Text('Payout details'),
              ),
            ),
          if (orders == null && _failed)
            Center(
              child: TextButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text("Couldn't load. Tap to retry."),
              ),
            )
          else if (orders == null)
            const Center(child: CircularProgressIndicator())
          else ...[
            if (_failed)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text(
                    "Couldn't update. Showing the last details we received.",
                    style: TextStyle(color: AuthColors.error)),
              ),
            SectionHeader(
                title: sections && !mine ? 'Current jobs' : 'Live bookings'),
            const SizedBox(height: 12),
            if (live.isEmpty) ...[
              EmptyState(
                  Icons.event_busy_rounded,
                  sections && !mine
                      ? 'No current customers'
                      : 'No live booking'),
              if (!sections || mine)
                Center(
                  child: TextButton(
                    onPressed: () => widget.onOpenTab(0),
                    child: const Text('Browse services'),
                  ),
                ),
            ],
            for (final o in live)
              _LiveCard(
                o,
                key: ValueKey(o.id),
                busy: _busy.contains(o.id),
                onConnect: () => widget.onOpenTab(1),
                onStatus: (status, {confirm}) => _act(
                    o,
                    () => status == 'accepted'
                        ? acceptJob(context, o.id)
                        : ProfileService.setOrderStatus(o.id, status),
                    confirm: confirm),
                onFinish: () => _finish(o),
                onCode: () => _enterCode(o),
                onBill: () => _openBill(o),
                onPay: () => _openPayment(o),
                onScan: () => _scanToPay(o),
                onRate: () => _rate(o),
                onCancel: () => _act(
                    o, () => ProfileService.cancelOrder(o.id),
                    confirm: 'Cancel this booking?'),
                onStage: (stage) =>
                    _act(o, () => ProfileService.setStage(o.id, stage)),
                onMoreDays: () => _needMoreDays(o),
                onTracking: (on) =>
                    _act(o, () => ProfileService.setTracking(o.id, on)),
              ),
            if (previous.isNotEmpty) ...[
              const SizedBox(height: 14),
              const SectionHeader(title: 'Previous work'),
              const SizedBox(height: 12),
              for (final o in previous)
                _PreviousCard(o, key: ValueKey(o.id), onRate: () => _rate(o)),
            ],
          ],
        ],
      ),
    );
  }
}

const _muted = TextStyle(color: HomeColors.muted, fontSize: 13.5);
const _strong = TextStyle(
    color: HomeColors.navy, fontSize: 17, fontWeight: FontWeight.w800);

typedef _OnStatus = void Function(String status, {String? confirm});

class _LiveCard extends StatelessWidget {
  const _LiveCard(
    this.o, {
    super.key,
    required this.busy,
    required this.onConnect,
    required this.onStatus,
    required this.onCancel,
    required this.onTracking,
    required this.onStage,
    required this.onMoreDays,
    required this.onFinish,
    required this.onCode,
    required this.onBill,
    required this.onPay,
    required this.onScan,
    required this.onRate,
  });

  final Order o;
  final bool busy;
  final VoidCallback onConnect, onCancel;
  final _OnStatus onStatus;
  final ValueChanged<bool> onTracking;
  final ValueChanged<String> onStage;
  final VoidCallback onMoreDays, onFinish, onCode, onBill, onPay, onScan, onRate;

  String get _headline => switch (o.status) {
        'pending' => o.asWorker
            ? 'New request. Accept or reject it.'
            : 'Waiting for the worker to accept',
        'accepted' => switch (o.stage) {
            'on_the_way' => o.asWorker
                ? 'You are on the way'
                : 'The worker is on the way',
            'arrived' => o.asWorker
                ? 'Work in progress'
                : 'The worker has arrived',
            'more_days' => 'Needs another visit',
            'otp' => o.asWorker
                ? 'Ask the customer for their code'
                : 'The worker says the work is done',
            'billing' => o.asWorker
                ? 'Code verified. Send the bill.'
                : 'Code verified. Waiting for the bill.',
            _ => o.asWorker
                ? 'You accepted this job'
                : 'The worker accepted your booking',
          },
        'completed' => 'Work completed. Bill below.',
        _ => 'The worker rejected this booking',
      };

  @override
  Widget build(BuildContext context) {
    final accepted = o.status == 'accepted';
    final pending = o.status == 'pending';
    return ProfileCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(o.service, style: _strong)),
              if (o.emergency) const _EmergencyTag(),
              StatusChip(o.status == 'cancelled' && o.rejected
                  ? 'declined'
                  : o.stage ?? o.status),
            ],
          ),
          const SizedBox(height: 4),
          Text(_headline, style: _muted),
          if (!o.asWorker && o.completionOtp != null) _CodeBox(o.completionOtp!),
          const SizedBox(height: 14),
          _Person(o),
          const Divider(height: 26),
          _Details(o),
          if (o.bill != null) _BillSummary(o.bill!),
          if (o.paymentStatus == 'paid')
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('Paid online',
                  style: TextStyle(
                      color: HomeColors.green, fontWeight: FontWeight.w800)),
            ),
          if (o.paymentStatus == 'due' && !o.asWorker)
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: HomeColors.blue),
              onPressed: onScan,
              icon: const Icon(Icons.qr_code_scanner_rounded),
              label: const Text('Scan to pay'),
            ),
          if (o.paymentStatus == 'due' && o.asWorker)
            FilledButton.icon(
              onPressed: onPay,
              icon: const Icon(Icons.qr_code_2_rounded),
              label: const Text('Show payment QR'),
            ),
          if (!o.asWorker && (o.canReview || o.myRating != null))
            _Rating(o, onRate),
          const SizedBox(height: 14),
          _Timeline(o),
          if (accepted && !o.asWorker && o.trackingEnabled == true) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context, rootNavigator: true).push(
                  MaterialPageRoute<void>(builder: (_) => TrackScreen(o))),
              icon: const Icon(Icons.location_on_rounded),
              label: const Text('Track worker'),
            ),
          ],
          // Null means the server does not support tracking yet.
          if (accepted && o.asWorker && o.trackingEnabled != null)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Allow customer to track me'),
              value: o.trackingEnabled!,
              onChanged: busy ? null : onTracking,
            ),
          if (accepted && o.asWorker && o.trackingEnabled == true)
            ValueListenableBuilder<String?>(
              valueListenable: TrackingService.problem,
              builder: (context, problem, _) => problem == null
                  ? const SizedBox.shrink()
                  : TextButton.icon(
                      onPressed: LocationService.openAppSettings,
                      icon: const Icon(Icons.location_off_rounded,
                          color: AuthColors.error),
                      label: Text(problem,
                          style: const TextStyle(color: AuthColors.error)),
                    ),
            ),
          if (accepted) ...[
            const SizedBox(height: 8),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: HomeColors.blue),
              onPressed: onConnect,
              icon: const Icon(Icons.forum_rounded),
              label: const Text('Connect'),
            ),
          ],
          if (o.asWorker && accepted && (o.stage == null || o.stage == 'more_days'))
            FilledButton.tonalIcon(
              onPressed: busy ? null : () => onStage('on_the_way'),
              icon: const Icon(Icons.directions_bike_rounded),
              label: const Text("I'm on the way"),
            ),
          if (o.asWorker && o.stage == 'on_the_way')
            FilledButton.tonalIcon(
              onPressed: busy ? null : () => onStage('arrived'),
              icon: const Icon(Icons.where_to_vote_rounded),
              label: const Text("I've arrived"),
            ),
          if (o.asWorker && o.stage == 'arrived')
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: HomeColors.green),
              onPressed: busy ? null : onFinish,
              icon: const Icon(Icons.task_alt_rounded),
              label: const Text('Work completed'),
            ),
          if (o.asWorker && o.stage == 'otp')
            FilledButton.icon(
              onPressed: busy ? null : onCode,
              icon: const Icon(Icons.password_rounded),
              label: const Text("Enter customer's code"),
            ),
          if (o.asWorker && o.stage == 'billing')
            FilledButton.icon(
              onPressed: busy ? null : onBill,
              icon: const Icon(Icons.receipt_long_rounded),
              label: const Text('Enter bill details'),
            ),
          if (o.asWorker && (o.stage == 'arrived' || o.stage == 'otp'))
            OutlinedButton.icon(
              onPressed: busy ? null : onMoreDays,
              icon: const Icon(Icons.event_repeat_rounded),
              label: const Text('Need more days'),
            ),
          if (o.asWorker && pending)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                          foregroundColor: AuthColors.error),
                      onPressed: busy
                          ? null
                          : () => onStatus('declined',
                              confirm: 'Reject this request?'),
                      child: const Text('Reject'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                          backgroundColor: HomeColors.blue),
                      onPressed: busy ? null : () => onStatus('accepted'),
                      child: const Text('Accept'),
                    ),
                  ),
                ],
              ),
            ),
          if (!o.asWorker && (pending || accepted) &&
              !const ['arrived', 'otp', 'billing'].contains(o.stage))
            TextButton(
              onPressed: busy ? null : onCancel,
              child: const Text('Cancel booking',
                  style: TextStyle(color: AuthColors.error)),
            ),
        ],
      ),
    );
  }
}

class _Rating extends StatelessWidget {
  const _Rating(this.o, this.onRate);

  final Order o;
  final VoidCallback onRate;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: o.canReview
            ? OutlinedButton.icon(
                onPressed: onRate,
                icon: const Icon(Icons.star_outline_rounded),
                label: const Text('Rate the worker'),
              )
            : Text('You rated this work ★ ${o.myRating}', style: _muted),
      );
}

class _PreviousCard extends StatelessWidget {
  const _PreviousCard(this.o, {super.key, required this.onRate});

  final Order o;
  final VoidCallback onRate;

  @override
  Widget build(BuildContext context) => ProfileCard(
        onTap: () => _showDetails(context),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(o.service, style: _strong),
                  if (o.person != null) Text(o.person!, style: _muted),
                  Text(fmtDate(o.scheduledAt), style: _muted),
                  if (!o.asWorker && (o.canReview || o.myRating != null))
                    _Rating(o, onRate),
                ],
              ),
            ),
            StatusChip(o.status == 'cancelled' && o.rejected
                ? 'declined'
                : o.stage ?? o.status),
            const Icon(Icons.chevron_right_rounded, color: HomeColors.muted),
          ],
        ),
      );

  void _showDetails(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        useSafeArea: true,
        useRootNavigator: true,
        builder: (_) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(o.service, style: _strong),
                const SizedBox(height: 14),
                _Person(o),
                const Divider(height: 26),
                _Details(o),
                if (o.bill != null) _BillSummary(o.bill!),
                const SizedBox(height: 14),
                _Timeline(o),
              ],
            ),
          ),
        ),
      );
}

/// The other party: the worker for a customer, the customer for a worker.
/// Never shows phone numbers or email.
class _Person extends StatelessWidget {
  const _Person(this.o);

  final Order o;

  @override
  Widget build(BuildContext context) {
    final name = o.person ?? (o.asWorker ? 'Customer' : 'Worker not assigned');
    final about = o.asWorker
        ? 'Customer'
        : [
            o.trade ?? 'Worker',
            if ((o.rating ?? 0) > 0) '★ ${o.rating}',
            if ((o.jobsDone ?? 0) > 0) '${o.jobsDone} jobs done',
          ].join(' · ');
    return Row(
      children: [
        CircleAvatar(
          radius: 24,
          backgroundColor: HomeColors.blue,
          child: Text(name.isEmpty ? '?' : name[0].toUpperCase(),
              style: const TextStyle(color: Colors.white, fontSize: 20)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name,
                  style: const TextStyle(
                      color: HomeColors.navy,
                      fontSize: 16,
                      fontWeight: FontWeight.w700)),
              Text(about, style: _muted),
            ],
          ),
        ),
      ],
    );
  }
}

class _Details extends StatelessWidget {
  const _Details(this.o);

  final Order o;

  @override
  Widget build(BuildContext context) {
    Widget row(IconData icon, String text) => Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 18, color: HomeColors.blue),
              const SizedBox(width: 10),
              Expanded(
                  child: Text(text,
                      style: const TextStyle(color: HomeColors.navy))),
            ],
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (o.issue != null) row(Icons.report_problem_outlined, o.issue!),
        if (o.scheduledAt != null)
          row(
              Icons.event_rounded,
              o.emergency
                  ? 'As soon as possible'
                  : 'Scheduled for ${fmtDate(o.scheduledAt)}'),
        if (o.stage == 'more_days' && o.nextVisitAt != null)
          row(
              Icons.event_repeat_rounded,
              [
                'Next visit ${fmtDate(o.nextVisitAt)}',
                if (o.visitNote != null) o.visitNote!,
              ].join('\n')),
        if (o.address.isNotEmpty) row(Icons.place_rounded, o.address),
        if (o.landmark != null) row(Icons.flag_outlined, o.landmark!),
        if (o.price != null && o.bill == null)
          row(Icons.payments_rounded, 'Estimate ₹${o.price}'),
        if (o.lat != null && o.lng != null)
          TextButton.icon(
            onPressed: () => Navigator.of(context, rootNavigator: true).push(
              MaterialPageRoute<void>(
                builder: (_) => LocationScreen(
                    initial: LatLng(o.lat!, o.lng!), readOnly: true),
              ),
            ),
            icon: const Icon(Icons.map_rounded),
            label: const Text('View exact location'),
          ),
      ],
    );
  }
}

/// Requested, then accepted or rejected, then completed, with the time of each.
class _Timeline extends StatelessWidget {
  const _Timeline(this.o);

  final Order o;

  @override
  Widget build(BuildContext context) {
    final closed = o.status == 'cancelled' || o.status == 'declined';
    final wasAccepted = o.acceptedAt != null ||
        o.status == 'accepted' ||
        o.status == 'completed';
    final steps = <(String, DateTime?, bool, Color)>[
      ('Booking requested', o.createdAt, true, HomeColors.blue),
      if (!closed || wasAccepted)
        ('Accepted by worker', o.acceptedAt, wasAccepted, HomeColors.blue),
      if (wasAccepted && (!closed || o.onTheWayAt != null))
        (
          'On the way',
          o.onTheWayAt,
          o.onTheWayAt != null,
          HomeColors.blue
        ),
      if (wasAccepted && (!closed || o.arrivedAt != null))
        ('Arrived', o.arrivedAt, o.arrivedAt != null, HomeColors.blue),
      if (closed)
        (
          o.rejected ? 'Rejected by worker' : 'Cancelled',
          o.cancelledAt,
          true,
          AuthColors.error
        )
      else
        (
          'Work completed',
          o.completedAt,
          o.status == 'completed',
          HomeColors.green
        ),
    ];
    return Column(
      children: [
        for (final (label, at, done, color) in steps)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                Icon(
                  done
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 18,
                  color: done ? color : HomeColors.muted,
                  semanticLabel: done ? 'Done' : 'Not yet',
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(label,
                      style: TextStyle(
                          color: done ? HomeColors.navy : HomeColors.muted,
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5)),
                ),
                if (done && at != null)
                  Text(fmtDate(at),
                      style: const TextStyle(
                          color: HomeColors.muted, fontSize: 12)),
              ],
            ),
          ),
      ],
    );
  }
}

class _EmergencyTag extends StatelessWidget {
  const _EmergencyTag();

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(right: 6),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
            color: AuthColors.error,
            borderRadius: BorderRadius.circular(12)),
        child: const Text('Emergency',
            style: TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700)),
      );
}

class _CodeBox extends StatelessWidget {
  const _CodeBox(this.code);

  final String code;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: HomeColors.blue.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(16)),
        child: Column(
          children: [
            Text(code,
                style: const TextStyle(
                    color: HomeColors.navy,
                    fontSize: 36,
                    letterSpacing: 12,
                    fontWeight: FontWeight.w800)),
            const Text('Share this code only after the work is done.',
                textAlign: TextAlign.center, style: _muted),
          ],
        ),
      );
}

class _BillSummary extends StatelessWidget {
  const _BillSummary(this.bill);

  final Bill bill;

  @override
  Widget build(BuildContext context) {
    Widget line(String label, int amount, [TextStyle? style]) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            children: [
              Expanded(child: Text(label, style: style ?? _muted)),
              Text('₹$amount', style: style ?? _muted),
            ],
          ),
        );
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Bill', style: _strong),
          line('Working charge', bill.labour),
          for (final (name, price) in bill.parts) line(name, price),
          line(
              'Travel, ${bill.distanceKm} km'
              '${bill.distanceAuto ? '' : ' (entered by worker)'}',
              bill.travel),
          if (bill.other > 0) line(bill.otherNote ?? 'Other', bill.other),
          const Divider(),
          line('Total', bill.total, _strong),
        ],
      ),
    );
  }
}
