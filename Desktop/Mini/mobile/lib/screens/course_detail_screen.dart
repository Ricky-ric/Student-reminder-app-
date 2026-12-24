// Language: Dart (Flutter)
// File: mobile/lib/screens/course_detail_screen.dart
// Purpose: Detail view inside a Course showing attached Lecturer/Class Rep
//          contacts with Call/WhatsApp/Email actions and course materials.

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dart:typed_data';
import '../models/assignment.dart';
import '../services/api_service.dart';
import 'pdfs_tab.dart';

class CourseDetailScreen extends StatefulWidget {
  final Course course;
  final ApiService apiService;
  final List<UnitPdf> pdfs;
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

  const CourseDetailScreen({
    super.key,
    required this.course,
    required this.apiService,
    required this.pdfs,
    required this.onUploadPdf,
    required this.onUpdateCheckpoint,
    required this.onCreateStudyReminder,
  });
  @override
  State<CourseDetailScreen> createState() => _CourseDetailScreenState();
}

class _CourseDetailScreenState extends State<CourseDetailScreen> {
  List<CourseContact> _contacts = [];
  bool _isLoading = true;
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    _loadContacts();
  }

  Future<void> _loadContacts() async {
    setState(() => _isLoading = true);
    try {
      final contacts = await widget.apiService.fetchContacts(
        courseId: widget.course.id,
      );
      if (mounted) {
        setState(() {
          _contacts = contacts;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not load contacts: $e')),
        );
      }
    }
  }

  String _normalizeForWhatsApp(String raw) {
    var digits = raw.replaceAll(RegExp(r'[^0-9+]'), '');
    if (digits.startsWith('+')) {
      digits = digits.substring(1);
    } else if (digits.startsWith('0') && digits.length == 10) {
      digits = '254${digits.substring(1)}';
    }
    return digits;
  }

  Future<void> _launchAction(Uri uri) async {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open ${uri.scheme}')),
      );
    }
  }

  void _showContactDialog({CourseContact? existing}) {
    final isEdit = existing != null;
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phone ?? '');
    final emailCtrl = TextEditingController(text: existing?.email ?? '');
    final officeCtrl = TextEditingController(text: existing?.officeHours ?? '');
    String selectedRole = existing?.role ?? 'Lecturer';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(isEdit ? 'Edit Contact' : 'Add Unit Contact'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: selectedRole,
                  decoration: const InputDecoration(labelText: 'Role'),
                  items: const [
                    DropdownMenuItem(value: 'Lecturer', child: Text('Lecturer')),
                    DropdownMenuItem(value: 'Class Rep', child: Text('Class Rep')),
                  ],
                  onChanged: (val) {
                    if (val != null) setDialogState(() => selectedRole = val);
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: nameCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Full Name'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Phone Number (e.g., 0712345678)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email (optional)'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: officeCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Office Hours / Room (optional)',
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
                final name = nameCtrl.text.trim();
                final phone = phoneCtrl.text.trim();
                if (name.isEmpty || phone.isEmpty) return;

                Navigator.pop(ctx);
                try {
                  if (isEdit) {
                    await widget.apiService.updateContact(
                      id: existing.id,
                      name: name,
                      role: selectedRole,
                      phone: phone,
                      courseId: widget.course.id,
                      email: emailCtrl.text.trim(),
                      officeHours: officeCtrl.text.trim(),
                    );
                  } else {
                    await widget.apiService.addContact(
                      name: name,
                      role: selectedRole,
                      phone: phone,
                      courseId: widget.course.id,
                      email: emailCtrl.text.trim(),
                      officeHours: officeCtrl.text.trim(),
                    );
                  }
                  _changed = true;
                  await _loadContacts();
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Failed to save contact: $e')),
                    );
                  }
                }
              },
              child: Text(isEdit ? 'Save Changes' : 'Save Contact'),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDeleteContact(CourseContact contact) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Contact?'),
        content: Text('Remove ${contact.name} (${contact.role}) from this unit?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                await widget.apiService.deleteContact(contact.id);
                _changed = true;
                await _loadContacts();
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Failed to delete contact: $e')),
                  );
                }
              }
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _changed);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.course.courseCode),
              Text(
                widget.course.unitName,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.normal),
              ),
            ],
          ),
        ),
        body: RefreshIndicator(
          onRefresh: _loadContacts,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 80),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Contacts',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  TextButton.icon(
                    onPressed: () => _showContactDialog(),
                    icon: const Icon(Icons.person_add_alt_1, size: 18),
                    label: const Text('Add Contact'),
                  ),
                ],
              ),
              if (_isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_contacts.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'No lecturer or class rep added for ${widget.course.courseCode} yet.',
                      style: TextStyle(color: Colors.grey.shade700),
                    ),
                  ),
                )
              else
                ..._contacts.map((c) {
                  final waDigits = _normalizeForWhatsApp(c.phone);
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                backgroundColor: c.role == 'Lecturer'
                                    ? Colors.indigo.shade100
                                    : Colors.teal.shade100,
                                child: Icon(
                                  c.role == 'Lecturer'
                                      ? Icons.school_outlined
                                      : Icons.group_outlined,
                                  color: Colors.black87,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      c.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 15,
                                      ),
                                    ),
                                    Text(
                                      c.officeHours.isNotEmpty
                                          ? '${c.role} • ${c.officeHours}'
                                          : c.role,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey.shade700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              PopupMenuButton<String>(
                                onSelected: (val) {
                                  if (val == 'edit') {
                                    _showContactDialog(existing: c);
                                  } else if (val == 'delete') {
                                    _confirmDeleteContact(c);
                                  }
                                },
                                itemBuilder: (_) => const [
                                  PopupMenuItem(value: 'edit', child: Text('Edit')),
                                  PopupMenuItem(value: 'delete', child: Text('Delete')),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            children: [
                              ActionChip(
                                avatar: const Icon(Icons.call, size: 16),
                                label: const Text('Call'),
                                onPressed: () =>
                                    _launchAction(Uri.parse('tel:${c.phone}')),
                              ),
                              ActionChip(
                                avatar: const Icon(Icons.chat, size: 16, color: Colors.teal),
                                label: const Text('WhatsApp'),
                                onPressed: () => _launchAction(
                                  Uri.parse('https://wa.me/$waDigits'),
                                ),
                              ),
                              if (c.email.isNotEmpty)
                                ActionChip(
                                  avatar: const Icon(Icons.email_outlined, size: 16),
                                  label: const Text('Email'),
                                  onPressed: () => _launchAction(
                                    Uri.parse('mailto:${c.email}'),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              const SizedBox(height: 20),
              const Text(
                'Course Material (PDFs & Checkpoints)',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 420,
                child: PdfsTab(
                  pdfs: widget.pdfs
                      .where(
                        (p) =>
                            p.courseCode.trim().toUpperCase() ==
                            widget.course.courseCode.trim().toUpperCase(),
                      )
                      .toList(),
                  isLoading: false,
                  onRefresh: () async {
                    await _loadContacts();
                  },
                  onUploadPdf: widget.onUploadPdf,
                  onUpdateCheckpoint: widget.onUpdateCheckpoint,
                  onCreateStudyReminder: widget.onCreateStudyReminder,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}