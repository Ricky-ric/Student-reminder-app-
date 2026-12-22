// Language: Dart (Flutter)
// File: mobile/lib/screens/my_courses_tab.dart
// Purpose: "My Courses" tab managing active semester units, Trash/Restore
//          (for resits/retakes), and General Class Rep contacts.

import 'package:flutter/material.dart';
import 'dart:typed_data';
import 'package:url_launcher/url_launcher.dart';
import '../models/assignment.dart';
import '../services/api_service.dart';
import 'course_detail_screen.dart';

class MyCoursesTab extends StatefulWidget {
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

  const MyCoursesTab({
    super.key, 
    required this.apiService,
    required this.pdfs,
    required this.onUploadPdf,
    required this.onUpdateCheckpoint,
    required this.onCreateStudyReminder
    
    });

  @override
  State<MyCoursesTab> createState() => _MyCoursesTabState();
}

class _MyCoursesTabState extends State<MyCoursesTab> {
  String _viewMode = 'Active'; // 'Active' or 'Trash'
  List<Course> _courses = [];
  List<CourseContact> _generalContacts = [];
  bool _isLoading = true;

  bool get _isTrashView => _viewMode == 'Trash';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        widget.apiService.fetchCourses(includeDeleted: _isTrashView),
        widget.apiService.fetchContacts(generalOnly: true),
      ]);
      if (mounted) {
        setState(() {
          _courses = results[0] as List<Course>;
          _generalContacts = results[1] as List<CourseContact>;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load courses: $e')),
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

  void _showCourseDialog({Course? existing}) {
    final isEdit = existing != null;
    final codeCtrl = TextEditingController(text: existing?.courseCode ?? '');
    final nameCtrl = TextEditingController(text: existing?.unitName ?? '');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isEdit ? 'Edit Course' : 'Add Semester Course'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: codeCtrl,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Course Code (e.g., CSC 412)',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: nameCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Unit Name (e.g., Distributed Systems)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final code = codeCtrl.text.trim();
              final name = nameCtrl.text.trim();
              if (code.isEmpty || name.isEmpty) return;

              Navigator.pop(ctx);
              try {
                if (isEdit) {
                  await widget.apiService.updateCourse(
                    id: existing.id,
                    courseCode: code,
                    unitName: name,
                  );
                } else {
                  await widget.apiService.addCourse(
                    courseCode: code,
                    unitName: name,
                  );
                }
                await _loadData();
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Could not save course: $e')),
                  );
                }
              }
            },
            child: Text(isEdit ? 'Save Changes' : 'Add Course'),
          ),
        ],
      ),
    );
  }

  void _showGeneralContactDialog({CourseContact? existing}) {
    final isEdit = existing != null;
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phone ?? '');
    final emailCtrl = TextEditingController(text: existing?.email ?? '');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isEdit ? 'Edit General Class Rep' : 'Add General Class Rep'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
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
          ],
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
              if (isEdit) {
                await widget.apiService.updateContact(
                  id: existing.id,
                  name: name,
                  role: 'Class Rep',
                  phone: phone,
                  courseId: null,
                  email: emailCtrl.text.trim(),
                );
              } else {
                await widget.apiService.addContact(
                  name: name,
                  role: 'Class Rep',
                  phone: phone,
                  courseId: null,
                  email: emailCtrl.text.trim(),
                );
              }
              await _loadData();
            },
            child: Text(isEdit ? 'Save Changes' : 'Save'),
          ),
        ],
      ),
    );
  }

  void _confirmPermanentDelete(Course course) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Permanently?'),
        content: Text(
          'Remove "${course.courseCode}" permanently? Any attached contacts will '
          'be moved to General so you don\'t lose their numbers.',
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
              await widget.apiService.permanentlyDeleteCourse(course.id);
              await _loadData();
            },
            child: const Text('Delete Forever'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: 'Active',
                    icon: Icon(Icons.menu_book_outlined),
                    label: Text('Active'),
                  ),
                  ButtonSegment(
                    value: 'Trash',
                    icon: Icon(Icons.delete_outline),
                    label: Text('Trash'),
                  ),
                ],
                selected: {_viewMode},
                onSelectionChanged: (sel) {
                  setState(() => _viewMode = sel.first);
                  _loadData();
                },
              ),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _loadData,
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 88),
                      children: [
                        if (!_isTrashView) ...[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'General (Class Rep)',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              TextButton.icon(
                                onPressed: () => _showGeneralContactDialog(),
                                icon: const Icon(Icons.person_add_alt_1, size: 16),
                                label: const Text('Add Rep'),
                              ),
                            ],
                          ),
                          
                          if (_generalContacts.isEmpty)
                            Card(
                              color: isDark
                                  ? const Color(0xFF1C1B2E)
                                  : Colors.grey.shade50,
                              child: const Padding(
                                padding: EdgeInsets.all(12),
                                child: Text(
                                  'No general class rep saved yet.',
                                  style: TextStyle(fontSize: 13),
                                ),
                              ),
                            )
                            else
                            ..._generalContacts.map((c) {
                              final waDigits = _normalizeForWhatsApp(c.phone);
                              return Card(
                                color: isDark
                                    ? const Color(0xFF102A28)
                                    : Colors.teal.shade50,
                                margin: const EdgeInsets.only(bottom: 6),
                                child: ListTile(
                                  leading: CircleAvatar(
                                    backgroundColor: isDark
                                        ? Colors.teal.shade900
                                        : Colors.teal.shade100,
                                    child: Icon(
                                      Icons.group_outlined,
                                      color: isDark
                                          ? Colors.teal.shade100
                                          : Colors.teal.shade900,
                                    ),
                                  ),
                                  title: Text(
                                    c.name,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color:
                                          isDark ? Colors.white : Colors.black87,
                                    ),
                                  ),
                                  subtitle: Text(
                                    '${c.role} • ${c.phone}',
                                    style: TextStyle(
                                      color: isDark
                                          ? Colors.white70
                                          : Colors.grey.shade700,
                                    ),
                                  ),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        icon: const Icon(Icons.call, size: 20),
                                        onPressed: () => launchUrl(
                                          Uri.parse('tel:${c.phone}'),
                                          mode: LaunchMode.externalApplication,
                                        ),
                                      ),
                                      IconButton(
                                        icon: Icon(
                                          Icons.chat,
                                          size: 20,
                                          color: isDark
                                              ? Colors.teal.shade200
                                              : Colors.teal,
                                        ),
                                        onPressed: () => launchUrl(
                                          Uri.parse('https://wa.me/$waDigits'),
                                          mode: LaunchMode.externalApplication,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }),
                          const SizedBox(height: 12),
                          const Text(
                            'Semester Courses',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                        ],
                        if (_courses.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 48),
                            child: Text(
                              _isTrashView
                                  ? 'Trash is empty.\nDeleted courses stay here for resits or retakes.'
                                  : 'No courses added yet.\nTap + Add Course to register your semester units.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 15),
                            ),
                          )
                        else
                          ..._courses.map((course) {
                            return Card(
                              margin: const EdgeInsets.only(bottom: 8),
                              child: ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: isDark 
                                   ? (_isTrashView
                                      ? Colors.white12
                                      : const Color(0xFF282545))
                                    : (_isTrashView
                                        ? Colors.grey.shade200
                                        : Colors.indigo.shade100),
                                  child: Icon(
                                    _isTrashView
                                        ? Icons.restore_from_trash
                                        : Icons.book_outlined,
                                    color: isDark
                                        ? (_isTrashView
                                            ? Colors.white70
                                            : const Color(0xFFC6C0FF))
                                            : Colors.black87,
                                  ),
                                ),
                                title: Text(
                                  '${course.courseCode} • ${course.unitName}',
                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                ),
                                subtitle: Text(
                                  '${course.contactCount} contact(s) • ${course.pdfCount} PDF(s)',
                                ),
                                onTap: _isTrashView
                                    ? null
                                    : () async {
                                        final changed = await Navigator.push<bool>(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) => CourseDetailScreen(
                                              course: course,
                                              apiService: widget.apiService,
                                              pdfs: widget.pdfs,
                                              onUploadPdf: widget.onUploadPdf,
                                              onUpdateCheckpoint: widget.onUpdateCheckpoint,
                                              onCreateStudyReminder: widget.onCreateStudyReminder,
                                            ),
                                          ),
                                        );
                                        if (changed == true) _loadData();
                                      },
                                trailing: _isTrashView
                                    ? Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          IconButton(
                                            tooltip: 'Restore',
                                            icon: const Icon(
                                              Icons.restore,
                                              color: Colors.teal,
                                            ),
                                            onPressed: () async {
                                              await widget.apiService
                                                  .restoreCourse(course.id);
                                              await _loadData();
                                            },
                                          ),
                                          IconButton(
                                            tooltip: 'Delete Forever',
                                            icon: const Icon(
                                              Icons.delete_forever,
                                              color: Colors.red,
                                            ),
                                            onPressed: () =>
                                                _confirmPermanentDelete(course),
                                          ),
                                        ],
                                      )
                                    : PopupMenuButton<String>(
                                        onSelected: (val) async {
                                          if (val == 'edit') {
                                            _showCourseDialog(existing: course);
                                          } else if (val == 'trash') {
                                            await widget.apiService
                                                .moveCourseToTrash(course.id);
                                            await _loadData();
                                          }
                                        },
                                        itemBuilder: (_) => const [
                                          PopupMenuItem(
                                            value: 'edit',
                                            child: Text('Edit'),
                                          ),
                                          PopupMenuItem(
                                            value: 'trash',
                                            child: Text('Move to Trash'),
                                          ),
                                        ],
                                      ),
                              ),
                            );
                          }),
                      ],
                    ),
            ),
          ),
        ],
      ),
      floatingActionButton: _isTrashView
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _showCourseDialog(),
              icon: const Icon(Icons.add),
              label: const Text('Add Course'),
            ),
    );
  }
}