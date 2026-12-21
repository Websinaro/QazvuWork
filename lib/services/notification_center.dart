import 'package:flutter/foundation.dart';

/// Holds the unread count for the bell badge on the home page.
/// Later: Firebase push + local notifications (new offers from workers,
/// service reminders) should update [unreadCount].
class NotificationCenter {
  NotificationCenter._();

  static final ValueNotifier<int> unreadCount = ValueNotifier<int>(0);
}
