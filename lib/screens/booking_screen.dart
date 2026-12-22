import 'dart:async';

import 'package:flutter/material.dart';

import '../components/auth_widgets.dart' show AuthColors;
import '../models/profile_models.dart';
import '../services/auth_service.dart';
import '../services/profile_service.dart';
import '../services/realtime_service.dart';
import '../theme/background_linear_gradient.dart';
import 'home/home_ui.dart';
import 'profile/profile_ui.dart';

/// Booking tab: live bookings first, previous work below.
/// Hosted inside [HomeScreen]'s Scaffold, so it has no Scaffold of its own.
class BookingScreen extends StatelessWidget {
  const BookingScreen({super.key, required this.onOpenTab});

  final ValueChanged<int> onOpenTab;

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

  /// A rejection stays on top for a day so the customer notices it.
  bool _isLive(Order o) {
    if (o.status == 'pending' || o.status == 'accepted') return true;
    final at = o.cancelledAt;
    return o.rejected &&
        !o.asWorker &&
        at != null &&
        DateTime.now().difference(at) < const Duration(hours: 24);
  }

  @override
  Widget build(BuildContext context) {
    final orders = _orders;
    final live = (orders ?? const <Order>[]).where(_isLive).toList()
      ..sort((a, b) {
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
    final previous =
        (orders ?? const <Order>[]).where((o) => !_isLive(o)).toList();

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
            const SectionHeader(title: 'Live bookings'),
            const SizedBox(height: 12),
            if (live.isEmpty) ...[
              const EmptyState(Icons.event_busy_rounded, 'No live booking'),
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
                    o, () => ProfileService.setOrderStatus(o.id, status),
                    confirm: confirm),
                onCancel: () => _act(
                    o, () => ProfileService.cancelOrder(o.id),
                    confirm: 'Cancel this booking?'),
                onTracking: (on) =>
                    _act(o, () => ProfileService.setTracking(o.id, on)),
              ),
            if (previous.isNotEmpty) ...[
              const SizedBox(height: 14),
              const SectionHeader(title: 'Previous work'),
              const SizedBox(height: 12),
              for (final o in previous) _PreviousCard(o, key: ValueKey(o.id)),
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
  });

  final Order o;
  final bool busy;
  final VoidCallback onConnect, onCancel;
  final _OnStatus onStatus;
  final ValueChanged<bool> onTracking;

  String get _headline => switch (o.status) {
        'pending' => o.asWorker
            ? 'New request. Accept or reject it.'
            : 'Waiting for the worker to accept',
        'accepted' => o.asWorker
            ? 'You accepted this job'
            : 'The worker accepted your booking',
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
              StatusChip(o.status == 'cancelled' && o.rejected
                  ? 'declined'
                  : o.status),
            ],
          ),
          const SizedBox(height: 4),
          Text(_headline, style: _muted),
          const SizedBox(height: 14),
          _Person(o),
          const Divider(height: 26),
          _Details(o),
          const SizedBox(height: 14),
          _Timeline(o),
          if (accepted && !o.asWorker && o.trackingEnabled == true) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => showComingSoon(context, 'Live tracking'),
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
          if (accepted) ...[
            const SizedBox(height: 8),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: HomeColors.blue),
              onPressed: onConnect,
              icon: const Icon(Icons.forum_rounded),
              label: const Text('Connect'),
            ),
          ],
          if (o.asWorker && accepted)
            TextButton(
              onPressed: busy
                  ? null
                  : () => onStatus('completed',
                      confirm: 'Mark this job as completed?'),
              child: const Text('Mark completed'),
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
          if (!o.asWorker && (pending || accepted))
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

class _PreviousCard extends StatelessWidget {
  const _PreviousCard(this.o, {super.key});

  final Order o;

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
                ],
              ),
            ),
            StatusChip(
                o.status == 'cancelled' && o.rejected ? 'declined' : o.status),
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
      children: [
        if (o.scheduledAt != null)
          row(Icons.event_rounded, 'Scheduled for ${fmtDate(o.scheduledAt)}'),
        if (o.address.isNotEmpty) row(Icons.place_rounded, o.address),
        if (o.price != null) row(Icons.payments_rounded, '₹${o.price}'),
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
