// Language: Dart (Flutter)
// File: mobile/lib/screens/home_screen.dart
// Purpose: Coordinates shared state across all 4 tabs (Tasks, Schedule, Unit PDFs, AI Chat),
//          hydrates from local cache immediately, queues offline writes, and replays
//          queued mutations to FastAPI automatically upon reconnection.

import '../theme/app_theme.dart';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../models/assignment.dart';
import '../services/api_service.dart';
import '../services/cache_service.dart';
import '../services/notification_service.dart';
import 'assignments_tab.dart';
import 'chat_tab.dart';
import 'pdfs_tab.dart';
import 'schedule_tab.dart';
import 'package:intl/intl.dart';
import '../utils/study_captions.dart';
import 'my_courses_tab.dart';
import '../theme/app_theme.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ApiService _apiService = ApiService();
  final CacheService _cacheService = CacheService.instance;

  List<Assignment> _assignments = [];
  List<ClassSchedule> _schedules = [];
  List<UnitPdf> _pdfs = [];

  bool _isLoading = true;
  bool _isOffline = false;
  int _pendingQueueCount = 0;
  DateTime? _lastSynced;
  String? _errorMessage;
  int _currentTabIndex = 0;
  late final String _dailyCaption;

  @override
  void initState() {
    super.initState();
    _dailyCaption = StudyCaptions.pickRandom();
    _initializeAllData();
  }

  /// Step 1: Hydrate Tasks, Class Schedules, and Unit PDFs immediately from disk cache,
  /// then flush any queued offline mutations and synchronize with FastAPI on port 8001.
  Future<void> _initializeAllData() async {
    final cachedResults = await Future.wait([
      _cacheService.loadCachedAssignments(),
      _cacheService.loadCachedSchedules(),
      _cacheService.loadCachedUnitPdfs(),
      _cacheService.getLastSyncedTime(),
      _cacheService.loadPendingMutations(),
    ]);

    final cachedAssignments = cachedResults[0] as List<Assignment>;
    final cachedSchedules = cachedResults[1] as List<ClassSchedule>;
    final cachedPdfs = cachedResults[2] as List<UnitPdf>;
    final lastSync = cachedResults[3] as DateTime?;
    final pendingMutations = cachedResults[4] as List<OfflineMutation>;

    final hasAnyCache = cachedAssignments.isNotEmpty ||
        cachedSchedules.isNotEmpty ||
        cachedPdfs.isNotEmpty;

    if (hasAnyCache && mounted) {
      setState(() {
        _assignments = cachedAssignments;
        _schedules = cachedSchedules;
        _pdfs = cachedPdfs;
        _lastSynced = lastSync;
        _pendingQueueCount = pendingMutations.length;
        _isLoading = false;
      });
    }

    await _syncAllWithBackend();
  }

  /// Replay queued offline operations in FIFO order before pulling fresh state.
  /// Returns the count of mutations successfully synced to the backend.
  Future<int> _replayOfflineMutations() async {
    final pending = await _cacheService.loadPendingMutations();
    if (pending.isEmpty) return 0;

    int syncedCount = 0;

    for (final mutation in pending) {
      try {
        switch (mutation.type) {
          case 'complete_assignment':
            final id = mutation.payload['id'] as int;
            await _apiService.markCompleted(id);
            break;
          case 'edit_assignment':
            await _apiService.updateAssignment(
              id: mutation.payload['id'] as int,
              courseCode: mutation.payload['course_code'] as String,
              title: mutation.payload['title'] as String,
              dueDate: DateTime.parse(mutation.payload['due_date'] as String),
              notes: (mutation.payload['notes'] ?? '') as String,
            );
            break;

          case 'delete_assignment':
            final id = mutation.payload['id'] as int;
            await _apiService.deleteAssignment(id);
            break;
          case 'delete_schedule':
            final id = mutation.payload['id'] as int;
            await _apiService.deleteSchedule(id);
            break;
          case 'edit_schedule':
            await _apiService.updateSchedule(
              id: mutation.payload['id'] as int,
              courseCode: mutation.payload['course_code'] as String,
              unitName: mutation.payload['unit_name'] as String,
              dayOfWeek: mutation.payload['day_of_week'] as String,
              startTime: mutation.payload['start_time'] as String,
              endTime: mutation.payload['end_time'] as String,
              venueType: mutation.payload['venue_type'] as String,
              venueDetail: (mutation.payload['venue_detail'] ?? '') as String,
              entryType: (mutation.payload['entry_type'] ?? 'Class') as String,
            );
            break;
          case 'update_checkpoint':
            final pdfId = mutation.payload['pdf_id'] as int;
            final lastPage = mutation.payload['last_page'] as int;
            final lastTopicNote =
                (mutation.payload['last_topic_note'] ?? '') as String;
            await _apiService.updateStudyProgress(
              pdfId: pdfId,
              lastPage: lastPage,
              lastTopicNote: lastTopicNote,
            );
            break;
        }

        // Remove from queue once FastAPI confirms the write succeeded
        await _cacheService.removeMutationById(mutation.id);
        syncedCount++;
      } catch (e) {
        // Ignore 404 Not Found (item was already completed/deleted on server)
        final errText = e.toString();
        if (errText.contains('(404)')) {
          await _cacheService.removeMutationById(mutation.id);
          continue;
        }
        // Rethrow network/timeout errors so remaining mutations stay safely queued
        rethrow;
      }
    }

    return syncedCount;
  }

  /// Flush offline mutation queue first, then fetch fresh Assignments, Schedules, and PDFs.
  Future<void> _syncAllWithBackend() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // 1. Drain any pending offline checkpoints/completions before reading server state
      final replayedCount = await _replayOfflineMutations();

      // 2. Fetch authoritative state from FastAPI
      final results = await Future.wait([
        _apiService.fetchAssignments(),
        _apiService.fetchSchedules(),
        _apiService.fetchUnitPdfs(),
      ]);

      final fetchedAssignments = results[0] as List<Assignment>;
      final fetchedSchedules = results[1] as List<ClassSchedule>;
      final fetchedPdfs = results[2] as List<UnitPdf>;

      await _cacheService.saveAllData(
        assignments: fetchedAssignments,
        schedules: fetchedSchedules,
        pdfs: fetchedPdfs,
      );
      await NotificationService.instance
          .syncAssignmentReminders(fetchedAssignments);

      final remainingQueue = await _cacheService.loadPendingMutations();

      if (!mounted) return;
      setState(() {
        _assignments = fetchedAssignments;
        _schedules = fetchedSchedules;
        _pdfs = fetchedPdfs;
        _isOffline = false;
        _pendingQueueCount = remainingQueue.length;
        _lastSynced = DateTime.now();
        _errorMessage = null;
      });

      if (replayedCount > 0 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Back online • Synced $replayedCount offline change${replayedCount == 1 ? '' : 's'}',
            ),
          ),
        );
      }
    } catch (e) {
      // Backend unreachable: serve cached Tasks, Class Schedules, and Unit PDFs
      final cachedResults = await Future.wait([
        _cacheService.loadCachedAssignments(),
        _cacheService.loadCachedSchedules(),
        _cacheService.loadCachedUnitPdfs(),
        _cacheService.getLastSyncedTime(),
        _cacheService.loadPendingMutations(),
      ]);

      final cachedAssignments = cachedResults[0] as List<Assignment>;
      final cachedSchedules = cachedResults[1] as List<ClassSchedule>;
      final cachedPdfs = cachedResults[2] as List<UnitPdf>;
      final lastSync = cachedResults[3] as DateTime?;
      final pendingMutations = cachedResults[4] as List<OfflineMutation>;

      if (!mounted) return;
      setState(() {
        _assignments = cachedAssignments;
        _schedules = cachedSchedules;
        _pdfs = cachedPdfs;
        _isOffline = true;
        _pendingQueueCount = pendingMutations.length;
        _lastSynced = lastSync;
        _errorMessage = cachedAssignments.isEmpty
            ? 'Offline and no cached data found.\n$e'
            : null;
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _handleAddAssignment({
    required String courseCode,
    required String title,
    required DateTime dueDate,
    String notes = '',
  }) async {
    try {
      await _apiService.createAssignment(
        courseCode: courseCode,
        title: title,
        dueDate: dueDate,
        notes: notes,
      );
      await _syncAllWithBackend();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Task / study reminder saved')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cannot create new tasks while offline.')),
      );
    }
  }

  Future<void> _handleCompleteAssignment(int id) async {
    // 1. Update local cache and UI immediately
    await _cacheService.removeAssignmentFromCache(id);
    setState(() {
      _assignments = _assignments.where((item) => item.id != id).toList();
    });
    await NotificationService.instance.syncAssignmentReminders(_assignments);

    // 2. Attempt live sync; if offline, enqueue mutation for automatic replay
    try {
      await _apiService.markCompleted(id);
      await _syncAllWithBackend();
    } catch (_) {
      await _cacheService.enqueueMutation(
        type: 'complete_assignment',
        payload: {'id': id},
      );
      final queue = await _cacheService.loadPendingMutations();
      if (!mounted) return;
      setState(() {
        _isOffline = true;
        _pendingQueueCount = queue.length;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Marked complete locally • Will sync automatically when online'),
        ),
      );
    }
  }
  Future<void> _handleEditAssignment({
    required int id,
    required String courseCode,
    required String title,
    required DateTime dueDate,
    String notes = '',
  }) async {
    // 1. Update local state & reschedule local notification immediately
    final updatedList = _assignments.map((item) {
      if (item.id != id) return item;
      return Assignment(
        id: item.id,
        courseCode: courseCode,
        title: title,
        dueDate: dueDate,
        notes: notes,
        isCompleted: item.isCompleted,
      );
    }).toList();

    setState(() => _assignments = updatedList);
    await _cacheService.saveAllData(
      assignments: updatedList,
      schedules: _schedules,
      pdfs: _pdfs,
    );
    await NotificationService.instance.syncAssignmentReminders(updatedList);

    // 2. Push to FastAPI; if offline, enqueue for automatic replay
    try {
      await _apiService.updateAssignment(
        id: id,
        courseCode: courseCode,
        title: title,
        dueDate: dueDate,
        notes: notes,
      );
      await _syncAllWithBackend();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Task updated & reminder rescheduled')),
      );
    } catch (_) {
      await _cacheService.enqueueMutation(
        type: 'edit_assignment',
        payload: {
          'id': id,
          'course_code': courseCode,
          'title': title,
          'due_date': dueDate.toIso8601String(),
          'notes': notes,
        },
      );
      final queue = await _cacheService.loadPendingMutations();
      if (!mounted) return;
      setState(() {
        _isOffline = true;
        _pendingQueueCount = queue.length;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Updated locally • Will sync when back online'),
        ),
      );
    }
  }

  Future<void> _handleDeleteAssignment(int id) async {
    // 1. Remove from local cache & cancel its notification immediately
    await _cacheService.removeAssignmentFromCache(id);
    setState(() {
      _assignments = _assignments.where((item) => item.id != id).toList();
    });
    await NotificationService.instance.syncAssignmentReminders(_assignments);

    // 2. Delete on FastAPI; if offline, enqueue for automatic replay
    try {
      await _apiService.deleteAssignment(id);
      await _syncAllWithBackend();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Task deleted')),
      );
    } catch (_) {
      await _cacheService.enqueueMutation(
        type: 'delete_assignment',
        payload: {'id': id},
      );
      final queue = await _cacheService.loadPendingMutations();
      if (!mounted) return;
      setState(() {
        _isOffline = true;
        _pendingQueueCount = queue.length;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Deleted locally • Will sync when back online'),
        ),
      );
    }
  }
  Future<void> _handleAddSchedule({
    required String courseCode,
    required String unitName,
    required String dayOfWeek,
    required String startTime,
    required String endTime,
    required String venueType,
    String venueDetail = '',
    String entryType = 'Class',
  }) async {
    try {
      await _apiService.createSchedule(
        courseCode: courseCode,
        unitName: unitName,
        dayOfWeek: dayOfWeek,
        startTime: startTime,
        endTime: endTime,
        venueType: venueType,
        venueDetail: venueDetail,
        entryType: entryType,
      );
      await _syncAllWithBackend();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cannot add classes while offline.')),
      );
    }
  }

  Future<void> _handleDeleteSchedule(int scheduleId) async {
    await _cacheService.removeScheduleFromCache(scheduleId);
    setState(() {
      _schedules = _schedules.where((item) => item.id != scheduleId).toList();
    });

    try {
      await _apiService.deleteSchedule(scheduleId);
      await _syncAllWithBackend();
    } catch (_) {
      await _cacheService.enqueueMutation(
        type: 'delete_schedule',
        payload: {'id': scheduleId},
      );
      final queue = await _cacheService.loadPendingMutations();
      if (!mounted) return;
      setState(() {
        _isOffline = true;
        _pendingQueueCount = queue.length;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Removed locally • Will sync deletion when back online'),
        ),
      );
    }
  }
Future<void> _handleEditSchedule({
    required int id,
    required String courseCode,
    required String unitName,
    required String dayOfWeek,
    required String startTime,
    required String endTime,
    required String venueType,
    String venueDetail = '',
    String entryType = 'Class',
  }) async {
    final updatedList = _schedules.map((item) {
      if (item.id != id) return item;
      return ClassSchedule(
        id: item.id,
        courseCode: courseCode,
        unitName: unitName,
        dayOfWeek: dayOfWeek,
        startTime: startTime,
        endTime: endTime,
        venueType: venueType,
        venueDetail: venueDetail,
        entryType: entryType,
      );
    }).toList();

    setState(() => _schedules = updatedList);
    await _cacheService.saveAllData(
      assignments: _assignments,
      schedules: updatedList,
      pdfs: _pdfs,
    );

    try {
      await _apiService.updateSchedule(
        id: id,
        courseCode: courseCode,
        unitName: unitName,
        dayOfWeek: dayOfWeek,
        startTime: startTime,
        endTime: endTime,
        venueType: venueType,
        venueDetail: venueDetail,
        entryType: entryType,
      );
      await _syncAllWithBackend();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Class schedule updated')),
      );
    } catch (_) {
      await _cacheService.enqueueMutation(
        type: 'edit_schedule',
        payload: {
          'id': id,
          'course_code': courseCode,
          'unit_name': unitName,
          'day_of_week': dayOfWeek,
          'start_time': startTime,
          'end_time': endTime,
          'venue_type': venueType,
          'venue_detail': venueDetail,
          'entry_type': entryType,
        },
      );
      final queue = await _cacheService.loadPendingMutations();
      if (!mounted) return;
      setState(() {
        _isOffline = true;
        _pendingQueueCount = queue.length;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Updated locally • Will sync when back online'),
        ),
      );
    }
  }
  Future<void> _handleUploadPdf({
    required String courseCode,
    required String unitName,
    required String title,
    required int totalPages,
    required String fileName,
    required Uint8List fileBytes,
  }) async {
    try {
      await _apiService.uploadUnitPdf(
        courseCode: courseCode,
        unitName: unitName,
        title: title,
        totalPages: totalPages,
        fileName: fileName,
        fileBytes: fileBytes,
      );
      await _syncAllWithBackend();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unit PDF uploaded successfully')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cannot upload PDFs while offline.')),
      );
    }
  }

  Future<void> _handleUpdateCheckpoint({
    required int pdfId,
    required int lastPage,
    required String lastTopicNote,
  }) async {
    // 1. Save locally immediately so progress is never lost
    await _cacheService.updateUnitPdfCheckpointInCache(
      pdfId: pdfId,
      lastPage: lastPage,
      lastTopicNote: lastTopicNote,
    );
    final updatedCache = await _cacheService.loadCachedUnitPdfs();
    if (mounted) {
      setState(() => _pdfs = updatedCache);
    }

    // 2. Push to backend or enqueue in offline mutation queue
    try {
      await _apiService.updateStudyProgress(
        pdfId: pdfId,
        lastPage: lastPage,
        lastTopicNote: lastTopicNote,
      );
      await _syncAllWithBackend();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Checkpoint saved & synced at Page $lastPage')),
      );
    } catch (_) {
      await _cacheService.enqueueMutation(
        type: 'update_checkpoint',
        payload: {
          'pdf_id': pdfId,
          'last_page': lastPage,
          'last_topic_note': lastTopicNote,
        },
      );
      final queue = await _cacheService.loadPendingMutations();
      if (!mounted) return;
      setState(() {
        _isOffline = true;
        _pendingQueueCount = queue.length;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Checkpoint queued at Page $lastPage • Will sync automatically when online',
          ),
        ),
      );
    }
  }
void _showNotificationSettingsSheet() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Notification Settings',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                'Reminders automatically scale with urgency (1 day, 6 hrs, or 2 hrs before). '
                'Items mentioning exam, CAT, midterm, or final use the high-priority Exam Alert channel.',
                style: TextStyle(
                  fontSize: 13,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.notifications_active_outlined),
                title: const Text('Enable Permissions & Exact Alarms'),
                subtitle: const Text('Required on Android 12+ for on-time alerts'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  Navigator.pop(ctx);
                  await NotificationService.instance.requestPermissions();
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Notification permissions checked')),
                  );
                },
              ),
              const Divider(),
              const Text(
             'Appearance',
             style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
           ),
           const SizedBox(height: 8),
           ValueListenableBuilder<ThemeMode>(
             valueListenable: AppTheme.modeNotifier,
             builder: (context, currentMode, _) {
               return SizedBox(
                 width: double.infinity,
                 child: SegmentedButton<ThemeMode>(
                   segments: const [
                     ButtonSegment(
                       value: ThemeMode.system,
                       icon: Icon(Icons.brightness_auto, size: 16),
                       label: Text('System'),
                     ),
                     ButtonSegment(
                       value: ThemeMode.light,
                       icon: Icon(Icons.light_mode_outlined, size: 16),
                       label: Text('Light'),
                     ),
                     ButtonSegment(
                       value: ThemeMode.dark,
                       icon: Icon(Icons.dark_mode_outlined, size: 16),
                       label: Text('Dark'),
                     ),
                   ],
                   selected: {currentMode},
                   onSelectionChanged: (sel) {
                     AppTheme.setThemeMode(sel.first);
                   },
                 ),
               );
             },
           ),
           const SizedBox(height: 16),
           
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.assignment_outlined, size: 18),
                      label: const Text('Test Task'),
                      onPressed: () async {
                        Navigator.pop(ctx);
                        await NotificationService.instance
                            .sendTestTaskNotification();
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      icon: const Icon(Icons.warning_amber_rounded, size: 18),
                      label: const Text('Test Exam'),
                      onPressed: () async {
                        Navigator.pop(ctx);
                        await NotificationService.instance
                            .sendTestExamNotification();
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
Widget _buildSideDrawer(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Drawer(
      backgroundColor: isDark ? const Color(0xFF12121A) : const Color(0xFFF8F9FE),
      child: SafeArea(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            // Account / Profile Header
            Container(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 18),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF1C1B2E)
                    : const Color(0xFF100B38),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: colorScheme.primary.withValues(alpha: 0.25),
                    child: const Icon(
                      Icons.person_outline,
                      size: 28,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Student Profile',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Local workspace • Beta',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Appearance / Theme Mode
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 18, 16, 8),
              child: Text(
                'Appearance',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: ValueListenableBuilder<ThemeMode>(
                valueListenable: AppTheme.modeNotifier,
                builder: (context, currentMode, _) {
                  return SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<ThemeMode>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                          value: ThemeMode.system,
                          icon: Icon(Icons.brightness_auto, size: 16),
                          label: Text('Auto'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.light,
                          icon: Icon(Icons.light_mode_outlined, size: 16),
                          label: Text('Light'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.dark,
                          icon: Icon(Icons.dark_mode_outlined, size: 16),
                          label: Text('Dark'),
                        ),
                      ],
                      selected: {currentMode},
                      onSelectionChanged: (sel) {
                        AppTheme.setThemeMode(sel.first);
                      },
                    ),
                  );
                },
              ),
            ),

            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Divider(indent: 16, endIndent: 16),
            ),

            // Notification Settings
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 2, 16, 4),
              child: Text(
                'Notifications',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.notifications_active_outlined),
              title: const Text('Enable Permissions'),
              subtitle: const Text('Notifications & exact alarms'),
              onTap: () async {
                Navigator.pop(context);
                await NotificationService.instance.requestPermissions();
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Notification permissions checked'),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.assignment_outlined),
              title: const Text('Test Task Reminder'),
              subtitle: const Text('Standard deadline channel'),
              onTap: () async {
                Navigator.pop(context);
                await NotificationService.instance.sendTestTaskNotification();
              },
            ),
            ListTile(
              leading: const Icon(Icons.warning_amber_rounded),
              title: const Text('Test Exam Alert'),
              subtitle: const Text('High-priority exam & CAT channel'),
              onTap: () async {
                Navigator.pop(context);
                await NotificationService.instance.sendTestExamNotification();
              },
            ),

            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Divider(indent: 16, endIndent: 16),
            ),

            // Future-ready slot for hosted backend sync
            ListTile(
              leading: const Icon(Icons.cloud_outlined),
              title: const Text('Backend Sync'),
              subtitle: Text(
                'Ready for multi-user hosting',
                style: TextStyle(
                  fontSize: 12,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
@override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: _buildSideDrawer(context),
      appBar: AppBar(),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 10),
            decoration: BoxDecoration(
              color: Theme.of(context)
                  .colorScheme
                  .surfaceContainerHighest
                  .withValues(alpha: 0.45),
              border: Border(
                bottom: BorderSide(
                  color: Theme.of(context).dividerColor.withValues(alpha: 0.4),
                ),
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          DateFormat('EEEE, d MMMM').format(DateTime.now()),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _dailyCaption,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontStyle: FontStyle.italic,
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_pendingQueueCount > 0)
                    Chip(
                      label: Text(
                        '$_pendingQueueCount queued',
                        style: const TextStyle(fontSize: 12),
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                  IconButton(
                    icon: const Icon(Icons.notifications_outlined),
                    tooltip: 'Notification Settings & Test',
                    onPressed: _showNotificationSettingsSheet,
                  ),
                  IconButton(
                    icon: Icon(_isOffline ? Icons.cloud_off : Icons.sync),
                    tooltip: _isOffline
                        ? 'Offline Mode ($_pendingQueueCount pending • Tap to Sync)'
                        : 'Sync All',
                    onPressed: _syncAllWithBackend,
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: IndexedStack(
              index: _currentTabIndex,
              children: [
                AssignmentsTab(
                  assignments: _assignments,
                  isLoading: _isLoading,
                  isOffline: _isOffline,
                  lastSynced: _lastSynced,
                  errorMessage: _errorMessage,
                  onRefresh: _syncAllWithBackend,
                  onComplete: _handleCompleteAssignment,
                  onAdd: _handleAddAssignment,
                  onEdit: _handleEditAssignment,
                  onDelete: _handleDeleteAssignment,
                ),
                ScheduleTab(
                  schedules: _schedules,
                  isLoading: _isLoading,
                  onRefresh: _syncAllWithBackend,
                  onAddSchedule: _handleAddSchedule,
                  onDeleteSchedule: _handleDeleteSchedule,
                  onEditSchedule: _handleEditSchedule,
                  assignments: _assignments,
                ),
                MyCoursesTab(
                  apiService: _apiService,
                  pdfs: _pdfs,
                  onUploadPdf: _handleUploadPdf,
                  onUpdateCheckpoint: _handleUpdateCheckpoint,
                  onCreateStudyReminder: _handleAddAssignment,
                  
                ),
                ChatTab(
                  apiService: _apiService,
                  onDatabaseMutated: _syncAllWithBackend,
                ),
              ],
            ),
          ),
        ],
      ),

      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentTabIndex,
        onDestinationSelected: (index) {
          setState(() => _currentTabIndex = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            selectedIcon: Icon(Icons.assignment),
            label: 'Tasks',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: 'Schedule',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book),
            label: 'My Courses',
          ),
          NavigationDestination(
            icon: Icon(Icons.smart_toy_outlined),
            selectedIcon: Icon(Icons.smart_toy),
            label: 'AI Chat',
          ),
        ],
      ),
    );
  }
}