import 'package:flutter/material.dart';

enum UrgencyLevel { done, overdue, urgent, warning, normal }

class TaskUrgencyStyle {
  final UrgencyLevel level;
  final Color accentColor;
  final Color badgeBgColor;
  final String label;

  const TaskUrgencyStyle({
    required this.level,
    required this.accentColor,
    required this.badgeBgColor,
    required this.label,
  });
}

class TaskUrgency {
  /// Computes urgency color and label from a due date.
  /// Pass [dueDate] as a DateTime or ISO-8601 String (via [parse]).
  static TaskUrgencyStyle evaluate({
    required DateTime dueDate,
    bool isCompleted = false,
    DateTime? now,
  }) {
    if (isCompleted) {
      return const TaskUrgencyStyle(
        level: UrgencyLevel.done,
        accentColor: Color(0xFF6B7280), // Muted grey
        badgeBgColor: Color(0xFFF3F4F6),
        label: 'Done',
      );
    }

    final current = now ?? DateTime.now();
    final remaining = dueDate.difference(current);

    if (remaining.isNegative) {
      final hoursAgo = remaining.inHours.abs();
      final text = hoursAgo < 24
          ? 'Overdue ${hoursAgo}h'
          : 'Overdue ${remaining.inDays.abs()}d';
      return TaskUrgencyStyle(
        level: UrgencyLevel.overdue,
        accentColor: const Color(0xFFB91C1C), // Deep red
        badgeBgColor: const Color(0xFFFEE2E2),
        label: text,
      );
    }

    if (remaining.inHours < 12) {
      final text = remaining.inMinutes < 60
          ? 'Due in ${remaining.inMinutes}m'
          : 'Due in ${remaining.inHours}h';
      return TaskUrgencyStyle(
        level: UrgencyLevel.urgent,
        accentColor: const Color(0xFFDC2626), // Red
        badgeBgColor: const Color(0xFFFEE2E2),
        label: text,
      );
    }

    if (remaining.inHours <= 48) {
      final text = remaining.inHours < 24
          ? 'Due in ${remaining.inHours}h'
          : 'Due tomorrow';
      return TaskUrgencyStyle(
        level: UrgencyLevel.warning,
        accentColor: const Color(0xFFD97706), // Amber
        badgeBgColor: const Color(0xFFFEF3C7),
        label: text,
      );
    }

    return TaskUrgencyStyle(
      level: UrgencyLevel.normal,
      accentColor: const Color(0xFF0F766E), // Teal
      badgeBgColor: const Color(0xFFCCFBF1),
      label: 'Due in ${remaining.inDays}d',
    );
  }

  /// Safe wrapper if your task model stores the deadline as an ISO-8601 String.
  static TaskUrgencyStyle fromIsoString({
    required String? isoDueDate,
    bool isCompleted = false,
  }) {
    final parsed = isoDueDate != null ? DateTime.tryParse(isoDueDate) : null;
    if (parsed == null) {
      return const TaskUrgencyStyle(
        level: UrgencyLevel.normal,
        accentColor: Color(0xFF0F766E),
        badgeBgColor: Color(0xFFCCFBF1),
        label: 'No due date',
      );
    }
    return evaluate(dueDate: parsed.toLocal(), isCompleted: isCompleted);
  }
}