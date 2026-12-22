import 'package:flutter/material.dart';

import '../models/connection.dart';
import '../services/auth_service.dart';
import '../services/call_service.dart';
import '../services/connect_service.dart';
import '../services/realtime_service.dart';
import '../theme/background_linear_gradient.dart';
import 'connect/chat_screen.dart';
import 'home/home_ui.dart';
import 'profile/profile_ui.dart';

typedef _Connections = ({List<Connection> current, List<Connection> previous});

/// Connect tab: the current booking first, previous ones below.
/// Hosted inside [HomeScreen]'s Scaffold, so it has no Scaffold of its own.
class ConnectScreen extends StatelessWidget {
  const ConnectScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PastelBackground(
      child: SafeArea(
        bottom: false,
        child: ValueListenableBuilder<bool>(
          valueListenable: AuthService.isLoggedIn,
          builder: (context, loggedIn, _) =>
              loggedIn ? const _ConnectList() : const _LoggedOut(),
        ),
      ),
    );
  }
}

class _LoggedOut extends StatelessWidget {
  const _LoggedOut();

  @override
  Widget build(BuildContext context) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const EmptyState(Icons.forum_rounded, 'Log in to see your bookings'),
            FilledButton(
              onPressed: () => requireLogin(context),
              child: const Text('Log in'),
            ),
          ],
        ),
      );
}

class _ConnectList extends StatefulWidget {
  const _ConnectList();

  @override
  State<_ConnectList> createState() => _ConnectListState();
}

class _ConnectListState extends State<_ConnectList> {
  _Connections? _data;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await ConnectService.connections();
      if (mounted) {
        setState(() {
          _data = data;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        // Bottom space keeps content clear of the floating nav bar.
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 130),
        children: [
          const Text('Connect',
              style: TextStyle(
                  color: HomeColors.navy,
                  fontSize: 28,
                  fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          const Text('Phone numbers stay private.',
              style: TextStyle(color: HomeColors.muted)),
          const SizedBox(height: 20),
          if (data == null && _failed)
            Center(
              child: TextButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text("Couldn't load. Tap to retry."),
              ),
            )
          else if (data == null)
            const Center(child: CircularProgressIndicator())
          else
            ValueListenableBuilder<Set<String>>(
              valueListenable: RealtimeService.unread,
              builder: (context, unread, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SectionHeader(title: 'Current booking'),
                  const SizedBox(height: 12),
                  if (data.current.isEmpty)
                    const EmptyState(
                        Icons.event_busy_rounded, 'No active booking'),
                  for (final c in data.current)
                    _ContactCard(c, unread: unread.contains(c.bookingId)),
                  if (data.previous.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    const SectionHeader(title: 'Previous'),
                    const SizedBox(height: 12),
                    for (final c in data.previous)
                      _ContactCard(c, unread: unread.contains(c.bookingId)),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ContactCard extends StatelessWidget {
  const _ContactCard(this.c, {required this.unread});

  final Connection c;
  final bool unread;

  @override
  Widget build(BuildContext context) {
    const muted = TextStyle(color: HomeColors.muted, fontSize: 13.5);
    final about = [
      c.isWorker ? (c.trade ?? 'Worker') : 'Customer',
      if ((c.rating ?? 0) > 0) '★ ${c.rating}',
      if ((c.jobsDone ?? 0) > 0) '${c.jobsDone} jobs',
    ].join(' · ');

    return ProfileCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: HomeColors.blue,
                child: Text(c.name.isEmpty ? '?' : c.name[0].toUpperCase(),
                    style: const TextStyle(color: Colors.white, fontSize: 22)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: HomeColors.navy,
                            fontSize: 17,
                            fontWeight: FontWeight.w800)),
                    Text(about, style: muted),
                  ],
                ),
              ),
              StatusChip(c.status),
            ],
          ),
          const SizedBox(height: 10),
          Text(
              [c.service, if (c.price != null) '₹${c.price}'].join(' · '),
              style: const TextStyle(
                  color: HomeColors.navy, fontWeight: FontWeight.w700)),
          Text(fmtDate(c.scheduledAt), style: muted),
          const SizedBox(height: 10),
          if (c.canConnect)
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: HomeColors.blue),
              onPressed: () => _showOptions(context),
              icon: Badge(
                isLabelVisible: unread,
                child: const Icon(Icons.forum_rounded),
              ),
              label: Text(unread ? 'Connect · new message' : 'Connect'),
            )
          else
            const Text('You can connect once the booking is accepted.',
                style: muted),
        ],
      ),
    );
  }

  Future<void> _showOptions(BuildContext context) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      useRootNavigator: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading:
                  const Icon(Icons.chat_bubble_rounded, color: HomeColors.blue),
              title: const Text('Message'),
              subtitle: Text('Chat with ${c.name} in the app'),
              onTap: () => Navigator.pop(sheet, 'message'),
            ),
            ListTile(
              leading: const Icon(Icons.call_rounded, color: HomeColors.green),
              title: const Text('Call'),
              subtitle: const Text('Encrypted in-app voice call'),
              onTap: () => Navigator.pop(sheet, 'call'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!context.mounted || choice == null) return;
    if (choice == 'message') {
      await Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => ChatScreen(connection: c)));
    } else {
      final problem = await CallService.call(c.bookingId, c.name);
      if (problem != null) CallService.warn(problem);
    }
  }
}
