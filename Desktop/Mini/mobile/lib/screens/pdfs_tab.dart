// Language: Dart (Flutter)
// File: mobile/lib/screens/pdfs_tab.dart
// Purpose: Tab 3 UI for uploading Unit PDFs, opening documents locally via OpenFilex,
//          bookmarking "Where I Left Off" (page number + topic), and scheduling
//          a study reminder in one tap.

import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:open_filex/open_filex.dart';
import '../models/assignment.dart';

class PdfsTab extends StatelessWidget {
  final List<UnitPdf> pdfs;
  final bool isLoading;
  final Future<void> Function() onRefresh;
  final Future<void> Function({
    required String courseCode,
    required String unitName,
    required String title,
    required int totalPages,
    required String fileName,
    required Uint8List fileBytes,
  }) onUploadPdf;
  final Future<void> Function({
    required int pdfId,
    required int lastPage,
    required String lastTopicNote,
  }) onUpdateCheckpoint;
  final Future<void> Function({
    required String courseCode,
    required String title,
    required DateTime dueDate,
    String notes,
  }) onCreateStudyReminder;

  const PdfsTab({
    super.key,
    required this.pdfs,
    required this.isLoading,
    required this.onRefresh,
    required this.onUploadPdf,
    required this.onUpdateCheckpoint,
    required this.onCreateStudyReminder,
  });

  void _showUploadPdfDialog(BuildContext context) {
    final codeController = TextEditingController();
    final unitController = TextEditingController();
    final titleController = TextEditingController();
    final pagesController = TextEditingController(text: '0');

    PlatformFile? selectedFile;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Upload Unit PDF'),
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
                const SizedBox(height: 8),
                TextField(
                  controller: titleController,
                  decoration: const InputDecoration(
                    labelText: 'Document Title (e.g., Module 1-3 Lecture Notes)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: pagesController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Total Pages (Optional)',
                  ),
                ),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  icon: const Icon(Icons.picture_as_pdf),
                  label: Text(
                    selectedFile == null
                        ? 'Choose PDF File'
                        : selectedFile!.name,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onPressed: () async {
                    final result = await FilePicker.platform.pickFiles(
                      type: FileType.custom,
                      allowedExtensions: ['pdf'],
                      withData: true,
                    );
                    if (result != null && result.files.isNotEmpty) {
                      setDialogState(() {
                        selectedFile = result.files.first;
                        if (titleController.text.isEmpty) {
                          titleController.text = selectedFile!.name
                              .replaceAll('.pdf', '')
                              .replaceAll('_', ' ');
                        }
                      });
                    }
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
                if (codeController.text.trim().isEmpty ||
                    unitController.text.trim().isEmpty ||
                    selectedFile == null ||
                    selectedFile!.bytes == null) {
                  return;
                }
                Navigator.pop(ctx);
                await onUploadPdf(
                  courseCode: codeController.text.trim(),
                  unitName: unitController.text.trim(),
                  title: titleController.text.trim().isEmpty
                      ? selectedFile!.name
                      : titleController.text.trim(),
                  totalPages: int.tryParse(pagesController.text.trim()) ?? 0,
                  fileName: selectedFile!.name,
                  fileBytes: selectedFile!.bytes!,
                );
              },
              child: const Text('Upload'),
            ),
          ],
        ),
      ),
    );
  }

  /// Modal to log "Where I Left Off" + optionally schedule a study reminder notification.
  void _showCheckpointDialog(BuildContext context, UnitPdf pdf) {
    final pageController =
        TextEditingController(text: pdf.lastPage.toString());
    final topicController = TextEditingController(text: pdf.lastTopicNote);
    bool scheduleReminder = true;
    DateTime reminderTime = DateTime.now().add(const Duration(days: 1, hours: 2));

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Where I Left Off • ${pdf.courseCode}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: pageController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: pdf.totalPages > 0
                        ? 'Page Stopped On (of ${pdf.totalPages})'
                        : 'Page Stopped On',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: topicController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Topic / Section Note',
                    hintText: 'e.g., Stopped at Raft Consensus Leader Election',
                  ),
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Remind me to resume studying'),
                  subtitle: Text(
                    DateFormat('EEE, MMM d • h:mm a').format(reminderTime),
                  ),
                  value: scheduleReminder,
                  onChanged: (val) =>
                      setDialogState(() => scheduleReminder = val),
                ),
                if (scheduleReminder)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      icon: const Icon(Icons.alarm),
                      label: const Text('Change Reminder Time'),
                      onPressed: () async {
                        final pickedDate = await showDatePicker(
                          context: ctx,
                          initialDate: reminderTime,
                          firstDate: DateTime.now(),
                          lastDate: DateTime.now().add(const Duration(days: 365)),
                        );
                        if (pickedDate == null || !ctx.mounted) return;
                        final pickedTime = await showTimePicker(
                          context: ctx,
                          initialTime: TimeOfDay.fromDateTime(reminderTime),
                        );
                        if (pickedTime == null) return;
                        setDialogState(() {
                          reminderTime = DateTime(
                            pickedDate.year,
                            pickedDate.month,
                            pickedDate.day,
                            pickedTime.hour,
                            pickedTime.minute,
                          );
                        });
                      },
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
                final pageNum = int.tryParse(pageController.text.trim()) ?? 1;
                final note = topicController.text.trim().isEmpty
                    ? 'Page $pageNum'
                    : topicController.text.trim();

                Navigator.pop(ctx);

                await onUpdateCheckpoint(
                  pdfId: pdf.id,
                  lastPage: pageNum,
                  lastTopicNote: note,
                );

                if (scheduleReminder) {
                  await onCreateStudyReminder(
                    courseCode: pdf.courseCode,
                    title: 'Study ${pdf.title} (Resume Page $pageNum)',
                    dueDate: reminderTime,
                    notes: 'Where you left off: $note',
                  );
                }
              },
              child: const Text('Save Checkpoint'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: onRefresh,
        child: isLoading && pdfs.isEmpty
            ? const Center(child: CircularProgressIndicator())
            : pdfs.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(24),
                    children: const [
                      SizedBox(height: 100),
                      Icon(Icons.menu_book, size: 56, color: Colors.deepOrange),
                      SizedBox(height: 12),
                      Text(
                        'No Unit PDFs uploaded yet.\nTap + Upload PDF to store notes and track where you left off.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 16),
                      ),
                    ],
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 80),
                    itemCount: pdfs.length,
                    itemBuilder: (context, index) {
                      final pdf = pdfs[index];
                      final localPath = pdf.fileUrl;
                      final progressFraction = (pdf.totalPages > 0)
                          ? (pdf.lastPage / pdf.totalPages).clamp(0.0, 1.0)
                          : null;

                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.picture_as_pdf,
                                      color: Colors.redAccent),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '${pdf.courseCode} • ${pdf.title}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                  Chip(
                                    label: Text(
                                      pdf.totalPages > 0
                                          ? 'Page ${pdf.lastPage} / ${pdf.totalPages}'
                                          : 'Page ${pdf.lastPage}',
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                pdf.unitName,
                                style: TextStyle(
                                  color: isDark
                                      ? Colors.white70
                                      : Colors.grey.shade700,
                                  fontSize: 13,
                                ),
                              ),
                              if (progressFraction != null) ...[
                                const SizedBox(height: 8),
                                LinearProgressIndicator(
                                  value: progressFraction,
                                  minHeight: 6,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ],
                              const SizedBox(height: 8),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? const Color(0xFF282545)
                                      : Colors.indigo.shade50,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'Left off: ${pdf.lastTopicNote}',
                                  style: TextStyle(
                                    color: isDark
                                        ? const Color(0xFFC6C0FF)
                                        : Colors.indigo.shade900,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  OutlinedButton.icon(
                                    icon:
                                        const Icon(Icons.open_in_new, size: 18),
                                    label: const Text('Open PDF'),
                                    onPressed: () async {
                                      final result =
                                          await OpenFilex.open(localPath);
                                      if (result.type != ResultType.done &&
                                          context.mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          SnackBar(
                                            content: Text(
                                                'Could not open PDF: ${result.message}'),
                                          ),
                                        );
                                      }
                                    },
                                  ),
                                  const SizedBox(width: 8),
                                  FilledButton.icon(
                                    icon: const Icon(Icons.bookmark_added,
                                        size: 18),
                                    label: const Text('Log Checkpoint'),
                                    onPressed: () =>
                                        _showCheckpointDialog(context, pdf),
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
        onPressed: () => _showUploadPdfDialog(context),
        icon: const Icon(Icons.upload_file),
        label: const Text('Upload PDF'),
      ),
    );
  }
}