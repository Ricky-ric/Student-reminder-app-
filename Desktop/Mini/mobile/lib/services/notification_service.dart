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

  static const String _taskChannelId = 'assignment_deadlines_channel';
  static const String _examChannelId = 'exam_alerts_channel';

  Future<void> requestPermissions() async {
    // Skip permission requests on Web; full permissions activate on Android builds
    if (kIsWeb) return;

    final androidImplementation =
        _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    await androidImplementation?.requestNotificationsPermission();
    await androidImplementation?.requestExactAlarmsPermission();
  } 
  Future<void> init() async {
    // Skip Android notification channel initialization when running in Chrome (Web)
    if (kIsWeb) return;

    tz.initializeTimeZones();
    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidSettings);
    await _plugin.initialize(initSettings);

    await requestPermissions();
      }

bool _isExamItem(Assignment item) {
    final text = '${item.title} ${item.notes}'.toLowerCase();
    return text.contains('exam') ||
        text.contains('cat') ||
        text.contains('midterm') ||
        text.contains('final');
  }

  DateTime _computeUrgencyTrigger(DateTime dueDate, DateTime now) {
    final remaining = dueDate.difference(now);
    if (remaining.inHours >= 72) {
      return dueDate.subtract(const Duration(days: 1));
    } else if (remaining.inHours >= 24) {
      return dueDate.subtract(const Duration(hours: 6));
    } else {
      return dueDate.subtract(const Duration(hours: 2));
    }
  }

  Future<void> syncAssignmentReminders(List<Assignment> assignments) async {
    if (kIsWeb) return;

    await _plugin.cancelAll();
    final now = DateTime.now();

    for (final item in assignments) {
      if (item.isCompleted) continue;

      DateTime triggerTime = _computeUrgencyTrigger(item.dueDate, now);
      if (triggerTime.isBefore(now) && item.dueDate.isAfter(now)) {
        triggerTime = now.add(const Duration(minutes: 1));
      }
      if (triggerTime.isBefore(now)) continue;

      final isExam = _isExamItem(item);
      final scheduledDate = tz.TZDateTime.from(triggerTime, tz.local);

      final androidDetails = isExam
          ? const AndroidNotificationDetails(
              _examChannelId,
              'Exam & CAT Alerts',
              channelDescription: 'High-priority alerts for upcoming exams and CATs',
              importance: Importance.max,
              priority: Priority.max,
              enableVibration: true,
              playSound: true,
            )
          : const AndroidNotificationDetails(
              _taskChannelId,
              'Assignment Deadlines',
              channelDescription: 'Urgency-based reminders for coursework',
              importance: Importance.high,
              priority: Priority.high,
            );

      await _plugin.zonedSchedule(
        item.id,
        isExam
            ? 'EXAM ALERT • ${item.courseCode}: ${item.title}'
            : '${item.courseCode}: ${item.title}',
        item.notes.isNotEmpty
            ? item.notes
            : (isExam
                ? 'Exam coming up soon. Double-check your venue and time.'
                : 'Due soon! Check your assignment tracker.'),
        scheduledDate,
        NotificationDetails(android: androidDetails),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    }
  }

  Future<void> sendTestTaskNotification() async {
    if (kIsWeb) return;
    const androidDetails = AndroidNotificationDetails(
      _taskChannelId,
      'Assignment Deadlines',
      channelDescription: 'Urgency-based reminders for coursework',
      importance: Importance.high,
      priority: Priority.high,
    );
    await _plugin.show(
      999901,
      'Test Task Reminder',
      'Your standard assignment notification is working.',
      const NotificationDetails(android: androidDetails),
    );
  }

  Future<void> sendTestExamNotification() async {
    if (kIsWeb) return;
    const androidDetails = AndroidNotificationDetails(
      _examChannelId,
      'Exam & CAT Alerts',
      channelDescription: 'High-priority alerts for upcoming exams and CATs',
      importance: Importance.max,
      priority: Priority.max,
      enableVibration: true,
      playSound: true,
    );
    await _plugin.show(
      999902,
      'TEST EXAM ALERT',
      'Your high-priority exam & CAT alert is working.',
      const NotificationDetails(android: androidDetails),
    );
  }  
}