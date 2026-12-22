// Language: Dart (Flutter)
// File: mobile/lib/widgets/today_summary_card.dart
// Purpose: Compact "Today & Next-Up" card showing the current or next class/exam
//          for today and the count of uncompleted assignments due within 48h.

import 'package:flutter/material.dart';
import '../models/assignment.dart';

class TodaySummaryCard extends StatelessWidget {
  final List<ClassSchedule> schedules;
  final List<Assignment> assignments;

  const TodaySummaryCard({
    super.key,
    required this.schedules,
    required this.assignments,
  });

  static const _weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  int _toMinutes(String hhmm) {
    final parts = hhmm.split(':');
    final h = parts.isNotEmpty ? int.tryParse(parts[0]) ?? 0 : 0;
    final m = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    return h * 60 + m;
  }

  String _formatCountdown(int diffMinutes) {
    if (diffMinutes <= 0) return 'Starting now';
    if (diffMinutes < 60) return 'In $diffMinutes min';
    final hours = diffMinutes ~/ 60;
    final mins = diffMinutes % 60;
    return mins == 0 ? 'In ${hours}h' : 'In ${hours}h ${mins}m';
  }

  int _countDueSoon() {
    final now = DateTime.now();
    final cutoff = now.add(const Duration(hours: 48));
    var count = 0;

    for (final a in assignments) {
      if (a.isCompleted) continue;
      final localDue = a.dueDate.isUtc ? a.dueDate.toLocal() : a.dueDate;
      if (localDue.isAfter(now) && localDue.isBefore(cutoff)) {
        count++;
      }
    }
    return count;
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final todayName = _weekdays[now.weekday - 1];
    final nowMinutes = now.hour * 60 + now.minute;

    final todaySessions = schedules
        .where((s) => s.dayOfWeek.toLowerCase() == todayName.toLowerCase())
        .toList()
      ..sort((a, b) => _toMinutes(a.startTime).compareTo(_toMinutes(b.startTime)));

    ClassSchedule? activeOrNext;
    bool isHappeningNow = false;

    for (final s in todaySessions) {
      final start = _toMinutes(s.startTime);
      final end = _toMinutes(s.endTime);
      if (nowMinutes >= start && nowMinutes < end) {
        activeOrNext = s;
        isHappeningNow = true;
        break;
      }
      if (start > nowMinutes) {
        activeOrNext = s;
        break;
      }
    }

    final dueSoonCount = _countDueSoon();
    final isExam = activeOrNext?.entryType.toLowerCase() == 'exam';
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final cardColor = isDark
        ? (isHappeningNow
            ? const Color(0xFF102A28)
            : (isExam ? const Color(0xFF2B2210) : const Color(0xFF1C1B2E)))
        : (isHappeningNow
            ? Colors.teal.shade50
            : (isExam ? Colors.amber.shade50 : Colors.indigo.shade50));

    final avatarBg = isDark
        ? (isHappeningNow
            ? Colors.teal.shade800
            : (isExam ? Colors.amber.shade900 : const Color(0xFF312E59)))
        : (isHappeningNow
            ? Colors.teal.shade100
            : (isExam ? Colors.amber.shade100 : Colors.indigo.shade100));

    final avatarIconColor = isDark ? Colors.white : Colors.black87;
    final titleColor = isDark ? Colors.white : Colors.black87;
    final subtitleColor =
        isDark ? Colors.white70 : Colors.grey.shade700;
    final badgeTextColor = isDark
        ? (isHappeningNow
            ? Colors.teal.shade200
            : (isExam ? Colors.amber.shade200 : const Color(0xFFB8B2FF)))
        : (isHappeningNow
            ? Colors.teal.shade800
            : (isExam ? Colors.amber.shade900 : Colors.indigo.shade800));

    return Card(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      color: cardColor,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: avatarBg,
              child: Icon(
                activeOrNext == null
                    ? Icons.wb_sunny_outlined
                    : (isExam ? Icons.fact_check_outlined : Icons.schedule),
                color: avatarIconColor,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: activeOrNext == null
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'All clear for $todayName',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            color: titleColor,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          todaySessions.isEmpty
                              ? 'No classes or exams scheduled today.'
                              : 'You have finished today\'s schedule.',
                          style: TextStyle(
                            fontSize: 12,
                            color: subtitleColor,
                          ),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isHappeningNow
                              ? 'Happening now • Ends ${activeOrNext.endTime}'
                              : '${isExam ? "Next exam" : "Next class"} • ${_formatCountdown(_toMinutes(activeOrNext.startTime) - nowMinutes)}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: badgeTextColor,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${activeOrNext.courseCode} • ${activeOrNext.unitName}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            color: titleColor,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${activeOrNext.startTime} - ${activeOrNext.endTime}'
                          '${activeOrNext.venueDetail.isNotEmpty ? " • ${activeOrNext.venueDetail}" : ""}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: subtitleColor,
                          ),
                        ),
                      ],
                    ),
            ),
            if (dueSoonCount > 0) ...[
              const SizedBox(width: 8),
              Chip(
                avatar: Icon(
                  Icons.assignment_late_outlined,
                  size: 15,
                  color: isDark ? Colors.red.shade200 : Colors.red.shade800,
                ),
                label: Text(
                  '$dueSoonCount due',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.red.shade100 : Colors.red.shade900,
                  ),
                ),
                backgroundColor:
                    isDark ? const Color(0xFF3A161A) : Colors.red.shade50,
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
              ),
            ],
          ],
        ),
      ),
    );
  }
}