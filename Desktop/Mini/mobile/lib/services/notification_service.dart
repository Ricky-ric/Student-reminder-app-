// Language: Dart (Flutter)
// File: mobile/lib/services/notification_service.dart
// Purpose: Safeguard Android notification calls with kIsWeb so Chrome previews run cleanly.

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../models/assignment.dart';

class NotificationService {
  static final NotificationService instance = NotificationService._internal();
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  Future<void> init() async {
    // Skip Android notification channel initialization when running in Chrome (Web)
    if (kIsWeb) return;

    tz.initializeTimeZones();
    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidSettings);
    await _plugin.initialize(initSettings);

    final androidImplementation =
        _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    await androidImplementation?.requestNotificationsPermission();
  }

  Future<void> syncAssignmentReminders(List<Assignment> assignments) async {
    // Skip local alarm scheduling on Web; full alarms activate on Android builds
    if (kIsWeb) return;

    await _plugin.cancelAll();
    final now = DateTime.now();

    for (final item in assignments) {
      if (item.isCompleted) continue;

      DateTime triggerTime = item.dueDate.subtract(const Duration(hours: 2));
      if (triggerTime.isBefore(now) && item.dueDate.isAfter(now)) {
        triggerTime = now.add(const Duration(minutes: 1));
      }
      if (triggerTime.isBefore(now)) continue;

      final scheduledDate = tz.TZDateTime.from(triggerTime, tz.local);
      const androidDetails = AndroidNotificationDetails(
        'assignment_deadlines_channel',
        'Assignment Deadlines',
        channelDescription: 'Reminders for upcoming university CATs and assignments',
        importance: Importance.high,
        priority: Priority.high,
      );

      await _plugin.zonedSchedule(
        item.id,
        '${item.courseCode}: ${item.title}',
        item.notes.isNotEmpty
            ? item.notes
            : 'Due soon! Check your assignment tracker.',
        scheduledDate,
        const NotificationDetails(android: androidDetails),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    }
  }
}