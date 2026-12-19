// Language: Dart (Flutter)
// File: mobile/lib/screens/assignments_tab.dart
// Purpose: Tab 1 UI displaying upcoming assignments plus a subtle offline banner when serving cached data.

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/assignment.dart';
import '../utils/task_urgency.dart';

class AssignmentsTab extends StatelessWidget {
  final List<Assignment> assignments;
  final bool isLoading;
  final bool isOffline;
  final DateTime? lastSynced;
  final String? errorMessage;
  final Future<void> Function() onRefresh;
  final Future<void> Function(int id) onComplete;

  final Future<void> Function({
    required String courseCode,
    required String title,
    required DateTime dueDate,
    String notes,
  }) onAdd;
final Future<void> Function(int id) onDelete;
  final Future<void> Function({
    required int id,
    required String courseCode,
    required String title,
    required DateTime dueDate,
    String notes,
  }) onEdit;

  const AssignmentsTab({
    super.key,
    required this.assignments,
    required this.isLoading,
    required this.isOffline,
    required this.lastSynced,
    required this.errorMessage,
    required this.onRefresh,
    required this.onComplete,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
  });

  /// Opens a modal dialog to manually create an assignment without using AI.
  void _showAddDialog(BuildContext context) {
    final courseController = TextEditingController();
    final titleController = TextEditingController();
    final notesController = TextEditingController();
    DateTime selectedDate = DateTime.now().add(const Duration(days: 2));

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('New Assignment'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: courseController,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Course Code (e.g., CSC 412)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: titleController,
                  decoration: const InputDecoration(
                    labelText: 'Assignment / CAT Title',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: notesController,
                  decoration: const InputDecoration(
                    labelText: 'Notes (Optional)',
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Due Date & Time'),
                  subtitle: Text(
                    DateFormat('EEE, MMM d • h:mm a').format(selectedDate),
                  ),
                  trailing: const Icon(Icons.calendar_today),
                  onTap: () async {
                    final pickedDate = await showDatePicker(
                      context: ctx,
                      initialDate: selectedDate,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (pickedDate == null || !ctx.mounted) return;

                    final pickedTime = await showTimePicker(
                      context: ctx,
                      initialTime: TimeOfDay.fromDateTime(selectedDate),
                    );
                    if (pickedTime == null) return;

                    setDialogState(() {
                      selectedDate = DateTime(
                        pickedDate.year,
                        pickedDate.month,
                        pickedDate.day,
                        pickedTime.hour,
                        pickedTime.minute,
                      );
                    });
                  },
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
                if (courseController.text.trim().isEmpty ||
                    titleController.text.trim().isEmpty) {
                  return;
                }
                Navigator.pop(ctx);
                await onAdd(
                  courseCode: courseController.text.trim(),
                  title: titleController.text.trim(),
                  dueDate: selectedDate,
                  notes: notesController.text.trim(),
                );
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
/// Opens a pre-filled modal dialog to edit or reschedule an existing assignment.
  void _showEditDialog(BuildContext context, Assignment item) {
    final courseController = TextEditingController(text: item.courseCode);
    final titleController = TextEditingController(text: item.title);
    final notesController = TextEditingController(text: item.notes);
    DateTime selectedDate = item.dueDate;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Edit / Reschedule Task'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: courseController,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Course Code (e.g., CSC 412)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: titleController,
                  decoration: const InputDecoration(
                    labelText: 'Assignment / CAT Title',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: notesController,
                  decoration: const InputDecoration(
                    labelText: 'Notes (Optional)',
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('New Due Date & Time'),
                  subtitle: Text(
                    DateFormat('EEE, MMM d • h:mm a').format(selectedDate),
                  ),
                  trailing: const Icon(Icons.calendar_today),
                  onTap: () async {
                    final pickedDate = await showDatePicker(
                      context: ctx,
                      initialDate: selectedDate.isBefore(DateTime.now())
                          ? DateTime.now()
                          : selectedDate,
                      firstDate: DateTime.now().subtract(const Duration(days: 30)),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (pickedDate == null || !ctx.mounted) return;

                    final pickedTime = await showTimePicker(
                      context: ctx,
                      initialTime: TimeOfDay.fromDateTime(selectedDate),
                    );
                    if (pickedTime == null) return;

                    setDialogState(() {
                      selectedDate = DateTime(
                        pickedDate.year,
                        pickedDate.month,
                        pickedDate.day,
                        pickedTime.hour,
                        pickedTime.minute,
                      );
                    });
                  },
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
                if (courseController.text.trim().isEmpty ||
                    titleController.text.trim().isEmpty) {
                  return;
                }
                Navigator.pop(ctx);
                  await onEdit!(
                    id: item.id,
                    courseCode: courseController.text.trim(),
                    title: titleController.text.trim(),
                    dueDate: selectedDate,
                    notes: notesController.text.trim(),
                  );
              },
              child: const Text('Save Changes'),
            ),
          ],
        ),
      ),
    );
  }

  /// Asks for confirmation before permanently deleting a task.
  void _confirmDelete(BuildContext context, Assignment item) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Task?'),
        content: Text('Remove "${item.courseCode} • ${item.title}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () async {
              Navigator.pop(ctx);
                await onDelete!(item.id);
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          // Banner shown whenever the app falls back to cached local storage
          if (isOffline)
            MaterialBanner(
              backgroundColor: Colors.amber.shade100,
              leading: Icon(Icons.cloud_off, color: Colors.amber.shade900),
              content: Text(
                lastSynced != null
                    ? 'Offline mode • Showing cached tasks (last synced ${DateFormat('MMM d, h:mm a').format(lastSynced!)})'
                    : 'Offline mode • Showing cached tasks',
                style: TextStyle(color: Colors.amber.shade900, fontSize: 13),
              ),
              actions: [
                TextButton(
                  onPressed: onRefresh,
                  child: const Text('Retry'),
                ),
              ],
            ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: onRefresh,
              child: _buildBody(context),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddDialog(context),
        icon: const Icon(Icons.add),
        label: const Text('Add Task'),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (isLoading && assignments.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (errorMessage != null && assignments.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 80),
          const Icon(Icons.cloud_off, size: 48, color: Colors.grey),
          const SizedBox(height: 12),
          Text(
            errorMessage!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.redAccent),
          ),
          const SizedBox(height: 12),
          Center(
            child: OutlinedButton(
              onPressed: onRefresh,
              child: const Text('Retry Connection'),
            ),
          ),
        ],
      );
    }

    if (assignments.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(24),
        children: const [
          SizedBox(height: 100),
          Icon(Icons.check_circle_outline, size: 56, color: Colors.teal),
          SizedBox(height: 12),
          Text(
            'No pending assignments!\nTap + or ask the AI Study Assistant to add one.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16),
          ),
        ],
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 80),
      itemCount: assignments.length,
      itemBuilder: (context, index) {
        final item = assignments[index];
        final urgency = TaskUrgency.evaluate(
          dueDate: item.dueDate,
          isCompleted: false,
        );

        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          clipBehavior: Clip.antiAlias,
          child: Container(
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(color: urgency.accentColor, width: 5),
              ),
            ),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: urgency.badgeBgColor,
                child: Text(
                  item.courseCode.split(' ').first,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: urgency.accentColor,
                  ),
                ),
              ),
              title: Text(
                '${item.courseCode} • ${item.title}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: urgency.badgeBgColor,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          urgency.label,
                          style: TextStyle(
                            color: urgency.accentColor,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Due: ${DateFormat('EEE, MMM d • h:mm a').format(item.dueDate)}',
                          style: const TextStyle(fontSize: 12),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  if (item.notes.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      item.notes,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
              trailing: PopupMenuButton<String>(
                tooltip: 'Task actions',
                onSelected: (value) {
                  if (value == 'done') {
                    onComplete(item.id);
                  } else if (value == 'edit') {
                    _showEditDialog(context, item);
                  } else if (value == 'delete') {
                    _confirmDelete(context, item);
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'done',
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.check_circle_outline, color: Colors.teal),
                      title: Text('Mark as done'),
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'edit',
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.edit_calendar_outlined, color: Colors.indigo),
                      title: Text('Edit / Reschedule'),
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'delete',
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.delete_outline, color: Colors.red),
                      title: Text('Delete'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}