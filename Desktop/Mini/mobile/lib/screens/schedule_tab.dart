// Language: Dart (Flutter)
// File: mobile/lib/screens/schedule_tab.dart
// Purpose: Tab 2 UI for managing weekly lectures, Lab/Physical/Online venues, and class times.

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/assignment.dart';

class ScheduleTab extends StatelessWidget {
  final List<ClassSchedule> schedules;
  final bool isLoading;
  final Future<void> Function() onRefresh;
  final Future<void> Function({
    required String courseCode,
    required String unitName,
    required String dayOfWeek,
    required String startTime,
    required String endTime,
    required String venueType,
    String venueDetail,
  }) onAddSchedule;
  final Future<void> Function(int scheduleId) onDeleteSchedule;

  const ScheduleTab({
    super.key,
    required this.schedules,
    required this.isLoading,
    required this.onRefresh,
    required this.onAddSchedule,
    required this.onEditSchedule,
    required this.onDeleteSchedule,
  });
final Future<void> Function({
    required int id,
    required String courseCode,
    required String unitName,
    required String dayOfWeek,
    required String startTime,
    required String endTime,
    required String venueType,
    String venueDetail,
  }) onEditSchedule;

  void _showAddClassDialog(BuildContext context) {
    final codeController = TextEditingController();
    final unitController = TextEditingController();
    final venueDetailController = TextEditingController();

    String selectedDay = 'Monday';
    String selectedVenueType = 'Lab';
    TimeOfDay startTime = const TimeOfDay(hour: 8, minute: 0);
    TimeOfDay endTime = const TimeOfDay(hour: 10, minute: 0);

    const days = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
    ];
    const venueTypes = ['Lab', 'Physical', 'Online'];

    String format24h(TimeOfDay t) =>
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Add Lecture / Lab Session'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: codeController,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Course Code (e.g., CSC 412)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: unitController,
                  decoration: const InputDecoration(
                    labelText: 'Unit Name (e.g., Distributed Systems)',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: selectedDay,
                  decoration: const InputDecoration(labelText: 'Day of Week'),
                  items: days
                      .map((d) => DropdownMenuItem(value: d, child: Text(d)))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setDialogState(() => selectedDay = val);
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.access_time, size: 18),
                        label: Text('Start: ${format24h(startTime)}'),
                        onPressed: () async {
                          final picked = await showTimePicker(
                            context: ctx,
                            initialTime: startTime,
                          );
                          if (picked != null) {
                            setDialogState(() => startTime = picked);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.access_time_filled, size: 18),
                        label: Text('End: ${format24h(endTime)}'),
                        onPressed: () async {
                          final picked = await showTimePicker(
                            context: ctx,
                            initialTime: endTime,
                          );
                          if (picked != null) {
                            setDialogState(() => endTime = picked);
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: selectedVenueType,
                  decoration: const InputDecoration(labelText: 'Venue Mode'),
                  items: venueTypes
                      .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setDialogState(() => selectedVenueType = val);
                    }
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: venueDetailController,
                  decoration: InputDecoration(
                    labelText: selectedVenueType == 'Online'
                        ? 'Meeting Link (Google Meet / Zoom)'
                        : selectedVenueType == 'Lab'
                            ? 'Lab Room (e.g., ICT Lab 2)'
                            : 'Lecture Hall (e.g., Science Complex 104)',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                if (codeController.text.trim().isEmpty ||
                    unitController.text.trim().isEmpty) {
                  return;
                }
                Navigator.pop(ctx);
                await onAddSchedule(
                  courseCode: codeController.text.trim(),
                  unitName: unitController.text.trim(),
                  dayOfWeek: selectedDay,
                  startTime: format24h(startTime),
                  endTime: format24h(endTime),
                  venueType: selectedVenueType,
                  venueDetail: venueDetailController.text.trim(),
                );
              },
              child: const Text('Save Class'),
            ),
          ],
        ),
      ),
    );
  }
TimeOfDay _parseTime24h(String timeStr) {
    final parts = timeStr.split(':');
    final hour = parts.isNotEmpty ? int.tryParse(parts[0]) ?? 8 : 8;
    final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    return TimeOfDay(hour: hour, minute: minute);
  }

  void _showEditClassDialog(BuildContext context, ClassSchedule cls) {
    final codeController = TextEditingController(text: cls.courseCode);
    final unitController = TextEditingController(text: cls.unitName);
    final venueDetailController = TextEditingController(text: cls.venueDetail);

    const days = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
    ];
    const venueTypes = ['Lab', 'Physical', 'Online'];

    String selectedDay = days.contains(cls.dayOfWeek) ? cls.dayOfWeek : 'Monday';
    String selectedVenueType =
        venueTypes.contains(cls.venueType) ? cls.venueType : 'Physical';
    TimeOfDay startTime = _parseTime24h(cls.startTime);
    TimeOfDay endTime = _parseTime24h(cls.endTime);

    String format24h(TimeOfDay t) =>
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Edit / Reschedule Class'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: codeController,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Course Code (e.g., CSC 412)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: unitController,
                  decoration: const InputDecoration(
                    labelText: 'Unit Name (e.g., Distributed Systems)',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: selectedDay,
                  decoration: const InputDecoration(labelText: 'Day of Week'),
                  items: days
                      .map((d) => DropdownMenuItem(value: d, child: Text(d)))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setDialogState(() => selectedDay = val);
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.access_time, size: 18),
                        label: Text('Start: ${format24h(startTime)}'),
                        onPressed: () async {
                          final picked = await showTimePicker(
                            context: ctx,
                            initialTime: startTime,
                          );
                          if (picked != null) {
                            setDialogState(() => startTime = picked);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.access_time_filled, size: 18),
                        label: Text('End: ${format24h(endTime)}'),
                        onPressed: () async {
                          final picked = await showTimePicker(
                            context: ctx,
                            initialTime: endTime,
                          );
                          if (picked != null) {
                            setDialogState(() => endTime = picked);
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: selectedVenueType,
                  decoration: const InputDecoration(labelText: 'Venue Mode'),
                  items: venueTypes
                      .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setDialogState(() => selectedVenueType = val);
                    }
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: venueDetailController,
                  decoration: InputDecoration(
                    labelText: selectedVenueType == 'Online'
                        ? 'Meeting Link (Google Meet / Zoom)'
                        : selectedVenueType == 'Lab'
                            ? 'Lab Room (e.g., ICT Lab 2)'
                            : 'Lecture Hall (e.g., Science Complex 104)',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                if (codeController.text.trim().isEmpty ||
                    unitController.text.trim().isEmpty) {
                  return;
                }
                Navigator.pop(ctx);
                await onEditSchedule(
                  id: cls.id,
                  courseCode: codeController.text.trim(),
                  unitName: unitController.text.trim(),
                  dayOfWeek: selectedDay,
                  startTime: format24h(startTime),
                  endTime: format24h(endTime),
                  venueType: selectedVenueType,
                  venueDetail: venueDetailController.text.trim(),
                );
              },
              child: const Text('Save Changes'),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDeleteClass(BuildContext context, ClassSchedule cls) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Class?'),
        content: Text(
          'Remove "${cls.courseCode} • ${cls.unitName}" (${cls.dayOfWeek} ${cls.startTime})?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () async {
              Navigator.pop(ctx);
              await onDeleteSchedule(cls.id);
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }
  Color _badgeColor(String venueType) {
    switch (venueType.toLowerCase()) {
      case 'lab':
        return Colors.deepPurple.shade100;
      case 'online':
        return Colors.teal.shade100;
      default:
        return Colors.blue.shade100;
    }
  }

  IconData _venueIcon(String venueType) {
    switch (venueType.toLowerCase()) {
      case 'lab':
        return Icons.computer;
      case 'online':
        return Icons.videocam;
      default:
        return Icons.meeting_room;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: onRefresh,
        child: isLoading && schedules.isEmpty
            ? const Center(child: CircularProgressIndicator())
            : schedules.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(24),
                    children: const [
                      SizedBox(height: 100),
                      Icon(Icons.calendar_month, size: 56, color: Colors.indigo),
                      SizedBox(height: 12),
                      Text(
                        'No lectures added yet.\nTap + Add Class to record your Lab, Physical, or Online timetable.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 16),
                      ),
                    ],
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 80),
                    itemCount: schedules.length,
                    itemBuilder: (context, index) {
                      final cls = schedules[index];
                      final isOnlineLink = cls.venueDetail.startsWith('http');

                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: _badgeColor(cls.venueType),
                            child: Icon(
                              _venueIcon(cls.venueType),
                              color: Colors.black87,
                            ),
                          ),
                          title: Text(
                            '${cls.courseCode} • ${cls.unitName}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 4),
                              Text(
                                '${cls.dayOfWeek} • ${cls.startTime} - ${cls.endTime}',
                                style: const TextStyle(fontWeight: FontWeight.w500),
                              ),
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  Chip(
                                    label: Text(
                                      cls.venueType,
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                    visualDensity: VisualDensity.compact,
                                    padding: EdgeInsets.zero,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      cls.venueDetail.isNotEmpty
                                          ? cls.venueDetail
                                          : 'Venue not specified',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (isOnlineLink)
                                IconButton(
                                  icon: const Icon(Icons.open_in_new, color: Colors.teal),
                                  tooltip: 'Join Online Class',
                                  onPressed: () => launchUrl(
                                    Uri.parse(cls.venueDetail),
                                    mode: LaunchMode.externalApplication,
                                  ),
                                ),
                              PopupMenuButton<String>(
                                tooltip: 'Class actions',
                                onSelected: (value) {
                                  if (value == 'edit') {
                                    _showEditClassDialog(context, cls);
                                  } else if (value == 'delete') {
                                    _confirmDeleteClass(context, cls);
                                  }
                                },
                                itemBuilder: (context) => const [
                                  PopupMenuItem(
                                    value: 'edit',
                                    child: ListTile(
                                      contentPadding: EdgeInsets.zero,
                                      leading: Icon(
                                        Icons.edit_calendar_outlined,
                                        color: Colors.indigo,
                                      ),
                                      title: Text('Edit / Reschedule'),
                                    ),
                                  ),
                                  PopupMenuItem(
                                    value: 'delete',
                                    child: ListTile(
                                      contentPadding: EdgeInsets.zero,
                                      leading: Icon(
                                        Icons.delete_outline,
                                        color: Colors.red,
                                      ),
                                      title: Text('Delete'),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddClassDialog(context),
        icon: const Icon(Icons.add),
        label: const Text('Add Class'),
      ),
    );
  }
}