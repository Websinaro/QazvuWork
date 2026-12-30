import 'package:flutter/material.dart';

import '../components/auth_widgets.dart';
import '../services/backend.dart';
import '../services/push_service.dart';
import 'home/home_ui.dart';
import 'profile/profile_ui.dart';

/// Saved notifications, newest first. Opening the page marks them read.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key, required this.onOpenTab});

  final ValueChanged<int> onOpenTab;

  static Future<List<Map<String, dynamic>>> _load() async {
    final items = Backend.items(await Backend.call('/notifications'));
    await Backend.call('/notifications/read', method: 'POST');
    await Backend.loadUser(); // clears the badge
    return items;
  }

  @override
  Widget build(BuildContext context) => AuthPage(
        title: 'Notifications',
        children: [
          LoadView<List<Map<String, dynamic>>>(
            load: _load,
            builder: (context, items, reload) => items.isEmpty
                ? const EmptyState(
                    Icons.notifications_off_outlined, 'No notifications yet')
                : Column(children: [
                    for (final n in items)
                      MenuTile(
                        icon: switch (n['type']) {
                          'message' => Icons.forum_rounded,
                          'call' => Icons.call_missed_rounded,
                          'review' => Icons.star_rounded,
                          _ => Icons.calendar_month_rounded,
                        },
                        title: '${n['title']}',
                        subtitle: '${n['body']}\n${formatWhen(n['at'])}',
                        onTap: () {
                          Navigator.of(context).popUntil((r) => r.isFirst);
                          final tab = PushService.tabFor('${n['type']}');
                          onOpenTab(tab ?? 2);
                        },
                      ),
                  ]),
          ),
        ],
      );
}

/// "30/12 7:20 PM" in the phone's time zone.
String formatWhen(Object? iso) {
  final d = DateTime.tryParse('$iso')?.toLocal();
  if (d == null) return '';
  final hour = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '${d.day}/${d.month} $hour:${d.minute.toString().padLeft(2, '0')} '
      '${d.hour < 12 ? 'AM' : 'PM'}';
}

/// The bell and search entry: needs an account.
void openNotifications(BuildContext context, ValueChanged<int> onOpenTab) {
  if (!requireLogin(context)) return;
  Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => NotificationsScreen(onOpenTab: onOpenTab)));
}
