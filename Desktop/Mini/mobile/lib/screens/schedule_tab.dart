// Language: Dart (Flutter)
// File: mobile/lib/screens/schedule_tab.dart
// Purpose: Tab 2 UI for managing weekly Classes and Exams with dynamic labels,
//          Edit/Reschedule, Delete, and one-tap online class links.

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/assignment.dart';
import '../widgets/today_summary_card.dart';

class ScheduleTab extends StatefulWidget {
  final List<ClassSchedule> schedules;
  final List<Assignment> assignments;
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
    String entryType,
  }) onAddSchedule;
  final Future<void> Function(int scheduleId) onDeleteSchedule;
  final Future<void> Function({
    required int id,
    required String courseCode,
    required String unitName,
    required String dayOfWeek,
    required String startTime,
    required String endTime,
    required String venueType,
    String venueDetail,
    String entryType,
  }) onEditSchedule;

  const ScheduleTab({
    super.key,
    required this.schedules,
    required this.isLoading,
    required this.onRefresh,
    required this.onAddSchedule,
    required this.onDeleteSchedule,
    required this.onEditSchedule,
    this.assignments = const [],
  });

  @override
  State<ScheduleTab> createState() => _ScheduleTabState();
}

class _ScheduleTabState extends State<ScheduleTab> {
  String _selectedEntryType = 'Class'; // 'Class' or 'Exam'

  bool get _isExamView => _selectedEntryType == 'Exam';

  TimeOfDay _parseTime24h(String timeStr) {
    final parts = timeStr.split(':');
    final hour = parts.isNotEmpty ? int.tryParse(parts[0]) ?? 8 : 8;
    final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    return TimeOfDay(hour: hour, minute: minute);
  }

  void _showScheduleDialog(BuildContext context, {ClassSchedule? existing}) {
    final isEdit = existing != null;
    final entryType = isEdit ? existing.entryType : _selectedEntryType;
    final isExam = entryType.toLowerCase() == 'exam';

    final codeController =
        TextEditingController(text: existing?.courseCode ?? '');
    final unitController =
        TextEditingController(text: existing?.unitName ?? '');
    final venueDetailController =
        TextEditingController(text: existing?.venueDetail ?? '');

    const days = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
    ];
    final venueTypes =
        isExam ? ['Physical', 'Lab', 'Online'] : ['Lab', 'Physical', 'Online'];

    String selectedDay =
        existing != null && days.contains(existing.dayOfWeek)
            ? existing.dayOfWeek
            : 'Monday';
    String selectedVenueType =
        existing != null && venueTypes.contains(existing.venueType)
            ? existing.venueType
            : (isExam ? 'Physical' : 'Lab');
    TimeOfDay startTime = existing != null
        ? _parseTime24h(existing.startTime)
        : const TimeOfDay(hour: 8, minute: 0);
    TimeOfDay endTime = existing != null
        ? _parseTime24h(existing.endTime)
        : const TimeOfDay(hour: 10, minute: 0);

    String format24h(TimeOfDay t) =>
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(
            isEdit
                ? (isExam ? 'Edit / Reschedule Exam' : 'Edit / Reschedule Class')
                : (isExam ? 'Add Exam Session' : 'Add Lecture / Lab Session'),
          ),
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
                  decoration: InputDecoration(
                    labelText: isExam
                        ? 'Exam Paper / Unit Name'
                        : 'Unit Name (e.g., Distributed Systems)',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedDay,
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
                  initialValue: selectedVenueType,
                  decoration: InputDecoration(
                    labelText: isExam ? 'Exam Mode' : 'Venue Mode',
                  ),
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
                        ? (isExam
                            ? 'Exam Portal / Meeting Link'
                            : 'Meeting Link (Google Meet / Zoom)')
                        : selectedVenueType == 'Lab'
                            ? 'Lab Room (e.g., ICT Lab 2)'
                            : (isExam
                                ? 'Exam Hall / Room (e.g., Main Hall B)'
                                : 'Lecture Hall (e.g., Science Complex 104)'),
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
                if (isEdit) {
                  await widget.onEditSchedule(
                    id: existing.id,
                    courseCode: codeController.text.trim(),
                    unitName: unitController.text.trim(),
                    dayOfWeek: selectedDay,
                    startTime: format24h(startTime),
                    endTime: format24h(endTime),
                    venueType: selectedVenueType,
                    venueDetail: venueDetailController.text.trim(),
                    entryType: entryType,
                  );
                } else {
                  await widget.onAddSchedule(
                    courseCode: codeController.text.trim(),
                    unitName: unitController.text.trim(),
                    dayOfWeek: selectedDay,
                    startTime: format24h(startTime),
                    endTime: format24h(endTime),
                    venueType: selectedVenueType,
                    venueDetail: venueDetailController.text.trim(),
                    entryType: entryType,
                  );
                }
              },
              child: Text(
                isEdit
                    ? 'Save Changes'
                    : (isExam ? 'Save Exam' : 'Save Class'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDelete(BuildContext context, ClassSchedule cls) {
    final isExam = cls.entryType.toLowerCase() == 'exam';
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isExam ? 'Delete Exam?' : 'Delete Class?'),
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
              await widget.onDeleteSchedule(cls.id);
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  Color _badgeColor(String venueType, bool isExam) {
    if (isExam) return Colors.amber.shade100;
    switch (venueType.toLowerCase()) {
      case 'lab':
        return Colors.deepPurple.shade100;
      case 'online':
        return Colors.teal.shade100;
      default:
        return Colors.blue.shade100;
    }
  }

  IconData _venueIcon(String venueType, bool isExam) {
    if (isExam) return Icons.fact_check_outlined;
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
    final filtered = widget.schedules
        .where((s) => s.entryType.toLowerCase() == _selectedEntryType.toLowerCase())
        .toList();

    return Scaffold(
      body: Column(
        children: [
          TodaySummaryCard(
            schedules: widget.schedules,
            assignments: widget.assignments,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: 'Class',
                    icon: Icon(Icons.school_outlined),
                    label: Text('Classes'),
                  ),
                  ButtonSegment(
                    value: 'Exam',
                    icon: Icon(Icons.fact_check_outlined),
                    label: Text('Exams'),
                  ),
                ],
                selected: {_selectedEntryType},
                onSelectionChanged: (selection) {
                  setState(() => _selectedEntryType = selection.first);
                },
              ),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: widget.onRefresh,
              child: widget.isLoading && filtered.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : filtered.isEmpty
                      ? ListView(
                          padding: const EdgeInsets.all(24),
                          children: [
                            const SizedBox(height: 80),
                            Icon(
                              _isExamView
                                  ? Icons.fact_check_outlined
                                  : Icons.calendar_month,
                              size: 56,
                              color: _isExamView
                                  ? Colors.amber.shade800
                                  : Colors.indigo,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              _isExamView
                                  ? 'No exams added yet.\nTap + Add Exam to record your exam timetable.'
                                  : 'No lectures added yet.\nTap + Add Class to record your Lab, Physical, or Online timetable.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 16),
                            ),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(12, 8, 12, 80),
                          itemCount: filtered.length,
                          itemBuilder: (context, index) {
                            final cls = filtered[index];
                            final isExam = cls.entryType.toLowerCase() == 'exam';
                            final isOnlineLink = cls.venueDetail.startsWith('http');

                            return Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              child: ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: _badgeColor(cls.venueType, isExam),
                                  child: Icon(
                                    _venueIcon(cls.venueType, isExam),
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
                                            isExam ? 'Exam • ${cls.venueType}' : cls.venueType,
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
                                        tooltip: isExam ? 'Open Exam Link' : 'Join Online Class',
                                        onPressed: () => launchUrl(
                                          Uri.parse(cls.venueDetail),
                                          mode: LaunchMode.externalApplication,
                                        ),
                                      ),
                                    PopupMenuButton<String>(
                                      tooltip: isExam ? 'Exam actions' : 'Class actions',
                                      onSelected: (value) {
                                        if (value == 'edit') {
                                          _showScheduleDialog(context, existing: cls);
                                        } else if (value == 'delete') {
                                          _confirmDelete(context, cls);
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
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showScheduleDialog(context),
        icon: const Icon(Icons.add),
        label: Text(_isExamView ? 'Add Exam' : 'Add Class'),
      ),
    );
  }
}