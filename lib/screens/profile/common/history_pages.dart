import 'package:flutter/material.dart';

import '../../../components/auth_widgets.dart';
import '../../../models/connection.dart';
import '../../../models/worker.dart';
import '../../../services/push_service.dart';
import '../../../services/saved_workers.dart';
import '../../home/worker_screen.dart';
import '../../../services/backend.dart';
import '../../../services/call_service.dart';
import '../../../services/connect_service.dart';
import '../../connect/chat_screen.dart';
import '../../notifications_screen.dart' show formatWhen;
import '../profile_ui.dart';

/// Bookings of every status, both as customer and as worker.
class BookingHistoryPage extends StatelessWidget {
  const BookingHistoryPage({super.key});

  @override
  Widget build(BuildContext context) => AuthPage(
        title: 'Booking history',
        children: [
          LoadView<List<Map<String, dynamic>>>(
            load: () async => Backend.items(await Backend.call('/orders')),
            builder: (context, items, reload) => items.isEmpty
                ? const EmptyState(Icons.event_busy_rounded, 'No bookings yet')
                : Column(children: [
                    for (final o in items)
                      ProfileCard(
                        child: Row(children: [
                          Expanded(
                            child: Text(
                              '${o['service']} with '
                              '${o['customerName'] ?? o['workerName']}\n'
                              '${formatWhen(o['scheduledAt'])} · ₹${o['price']}',
                            ),
                          ),
                          StatusChip('${o['status']}'),
                        ]),
                      ),
                  ]),
          ),
        ],
      );
}

class MessageHistoryPage extends StatelessWidget {
  const MessageHistoryPage({super.key});

  @override
  Widget build(BuildContext context) => AuthPage(
        title: 'Message history',
        children: [
          LoadView<List<Connection>>(
            load: () async {
              final c = await ConnectService.connections();
              return [...c.current, ...c.previous]
                  .where((x) => x.canConnect)
                  .toList();
            },
            builder: (context, items, reload) => items.isEmpty
                ? const EmptyState(Icons.forum_outlined, 'No chats yet')
                : Column(children: [
                    for (final c in items)
                      MenuTile(
                        icon: Icons.forum_rounded,
                        title: c.name,
                        subtitle: c.service,
                        onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                                builder: (_) => ChatScreen(connection: c))),
                      ),
                  ]),
          ),
        ],
      );
}

class CallHistoryPage extends StatelessWidget {
  const CallHistoryPage({super.key});

  Future<void> _callBack(Map<String, dynamic> c) async {
    if (c['canCall'] != true) {
      CallService.warn('This booking is closed for calls.');
      return;
    }
    final problem =
        await CallService.call('${c['bookingId']}', '${c['name']}');
    if (problem != null) CallService.warn(problem);
  }

  @override
  Widget build(BuildContext context) => AuthPage(
        title: 'Call history',
        children: [
          LoadView<List<Map<String, dynamic>>>(
            load: () async =>
                Backend.items(await Backend.call('/calls/history')),
            builder: (context, items, reload) => items.isEmpty
                ? const EmptyState(Icons.call_outlined, 'No calls yet')
                : Column(children: [
                    for (final c in items)
                      MenuTile(
                        icon: c['status'] != 'answered'
                            ? Icons.call_missed_rounded
                            : c['outgoing'] == true
                                ? Icons.call_made_rounded
                                : Icons.call_received_rounded,
                        title: '${c['name']}',
                        subtitle: '${formatWhen(c['at'])} · '
                            '${c['status'] == 'answered' ? '${c['seconds']} sec' : c['status']}',
                        onTap: () => _callBack(c),
                      ),
                  ]),
          ),
        ],
      );
}

class SavedWorkersPage extends StatelessWidget {
  const SavedWorkersPage({super.key});

  Future<void> _open(BuildContext context, Map<String, dynamic> s,
      Future<void> Function() reload) async {
    final navigator = Navigator.of(context);
    final worker = Worker(
        id: '${s['id']}',
        name: '${s['name']}',
        trade: '${s['trade']}',
        rating: 0,
        available: true); // the server refuses a booking if busy
    await navigator.push(MaterialPageRoute<void>(
        builder: (_) => WorkerScreen(
            worker: worker,
            onOpenTab: (tab) {
              navigator.popUntil((r) => r.isFirst);
              PushService.openTab.value = tab;
            })));
    if (context.mounted) await reload();
  }

  @override
  Widget build(BuildContext context) => AuthPage(
        title: 'Saved workers',
        children: [
          LoadView<List<Map<String, dynamic>>>(
            load: SavedWorkers.all,
            builder: (context, items, reload) => items.isEmpty
                ? const EmptyState(
                    Icons.bookmark_border_rounded, 'No saved workers yet')
                : Column(children: [
                    for (final s in items)
                      MenuTile(
                        icon: Icons.bookmark_rounded,
                        title: '${s['name']}',
                        subtitle: '${s['trade']}',
                        onTap: () => _open(context, s, reload),
                      ),
                  ]),
          ),
        ],
      );
}
