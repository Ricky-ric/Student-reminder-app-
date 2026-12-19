// Language: Dart (Flutter)
// Package: shared_preferences, dart:convert
// File: mobile/lib/services/cache_service.dart
// Purpose: Persists Assignments, Class Schedules, and Unit PDF study checkpoints locally,
//          and maintains a durable FIFO offline mutation queue so offline task completions,
//          schedule deletions, and PDF checkpoints replay automatically on reconnect.

import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/assignment.dart';

/// Represents a queued offline write operation to be replayed to FastAPI once online.
class OfflineMutation {
  final String id;
  final String type; // 'complete_assignment', 'delete_schedule', or 'update_checkpoint'
  final Map<String, dynamic> payload;
  final String createdAt;

  OfflineMutation({
    required this.id,
    required this.type,
    required this.payload,
    required this.createdAt,
  });

  factory OfflineMutation.fromJson(Map<String, dynamic> json) {
    return OfflineMutation(
      id: (json['id'] ?? '') as String,
      type: (json['type'] ?? '') as String,
      payload: Map<String, dynamic>.from(json['payload'] ?? {}),
      createdAt: (json['created_at'] ?? '') as String,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type,
      'payload': payload,
      'created_at': createdAt,
    };
  }
}

class CacheService {
  // Singleton instance shared across screens
  static final CacheService instance = CacheService._internal();
  CacheService._internal();

  static const String _assignmentsKey = 'cached_assignments_v2';
  static const String _schedulesKey = 'cached_schedules_v2';
  static const String _pdfsKey = 'cached_unit_pdfs_v2';
  static const String _lastSyncedKey = 'cached_all_last_synced_v2';
  static const String _mutationQueueKey = 'offline_mutation_queue_v1';

  // ===========================================================================
  // FULL SNAPSHOT SAVE & TIMESTAMP
  // ===========================================================================

  /// Persist Assignments, Class Schedules, and Unit PDFs atomically after a backend sync.
  Future<void> saveAllData({
    required List<Assignment> assignments,
    required List<ClassSchedule> schedules,
    required List<UnitPdf> pdfs,
  }) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(
      _assignmentsKey,
      jsonEncode(assignments.map((item) => item.toJson()).toList()),
    );
    await prefs.setString(
      _schedulesKey,
      jsonEncode(schedules.map((item) => item.toJson()).toList()),
    );
    await prefs.setString(
      _pdfsKey,
      jsonEncode(pdfs.map((item) => item.toJson()).toList()),
    );
    await prefs.setString(_lastSyncedKey, DateTime.now().toIso8601String());
  }

  /// Retrieve the timestamp of the last successful backend sync, if available.
  Future<DateTime?> getLastSyncedTime() async {
    final prefs = await SharedPreferences.getInstance();
    final rawTime = prefs.getString(_lastSyncedKey);
    if (rawTime == null) return null;
    return DateTime.tryParse(rawTime);
  }

  // ===========================================================================
  // OFFLINE MUTATION QUEUE (FIFO PERSISTENCE)
  // ===========================================================================

  /// Load all pending offline mutations in chronological order.
  Future<List<OfflineMutation>> loadPendingMutations() async {
    final prefs = await SharedPreferences.getInstance();
    final rawJson = prefs.getString(_mutationQueueKey);
    if (rawJson == null || rawJson.isEmpty) return [];

    final List<dynamic> decoded = jsonDecode(rawJson);
    return decoded
        .map((item) => OfflineMutation.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  /// Save the updated list of pending mutations back to local disk.
  Future<void> _saveMutationQueue(List<OfflineMutation> queue) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _mutationQueueKey,
      jsonEncode(queue.map((m) => m.toJson()).toList()),
    );
  }

  /// Append a new offline write operation to the queue.
  /// For 'update_checkpoint', replaces any older queued checkpoint for the same PDF ID
  /// so only the latest page/topic note is replayed on reconnect.
  Future<void> enqueueMutation({
    required String type,
    required Map<String, dynamic> payload,
  }) async {
    final queue = await loadPendingMutations();

    if (type == 'update_checkpoint' && payload.containsKey('pdf_id')) {
      queue.removeWhere(
        (m) => m.type == 'update_checkpoint' && m.payload['pdf_id'] == payload['pdf_id'],
      );
    }

    final mutation = OfflineMutation(
      id: '${DateTime.now().microsecondsSinceEpoch}_$type',
      type: type,
      payload: payload,
      createdAt: DateTime.now().toIso8601String(),
    );

    queue.add(mutation);
    await _saveMutationQueue(queue);
  }

  /// Remove a single mutation from the queue after FastAPI confirms it succeeded.
  Future<void> removeMutationById(String mutationId) async {
    final queue = await loadPendingMutations();
    queue.removeWhere((m) => m.id == mutationId);
    await _saveMutationQueue(queue);
  }

  // ===========================================================================
  // ASSIGNMENTS CACHE & OPTIMISTIC UPDATES
  // ===========================================================================

  Future<void> saveAssignments(List<Assignment> assignments) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _assignmentsKey,
      jsonEncode(assignments.map((item) => item.toJson()).toList()),
    );
  }

  Future<List<Assignment>> loadCachedAssignments() async {
    final prefs = await SharedPreferences.getInstance();
    final rawJson = prefs.getString(_assignmentsKey);
    if (rawJson == null || rawJson.isEmpty) return [];

    final List<dynamic> decoded = jsonDecode(rawJson);
    return decoded
        .map((item) => Assignment.fromJson(item as Map<String, dynamic>))
        .where((item) => !item.isCompleted)
        .toList();
  }

  Future<void> removeAssignmentFromCache(int assignmentId) async {
    final current = await loadCachedAssignments();
    final updated = current.where((item) => item.id != assignmentId).toList();
    await saveAssignments(updated);
  }

  // ===========================================================================
  // CLASS SCHEDULES CACHE & OPTIMISTIC UPDATES
  // ===========================================================================

  Future<void> saveSchedules(List<ClassSchedule> schedules) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _schedulesKey,
      jsonEncode(schedules.map((item) => item.toJson()).toList()),
    );
  }

  Future<List<ClassSchedule>> loadCachedSchedules() async {
    final prefs = await SharedPreferences.getInstance();
    final rawJson = prefs.getString(_schedulesKey);
    if (rawJson == null || rawJson.isEmpty) return [];

    final List<dynamic> decoded = jsonDecode(rawJson);
    return decoded
        .map((item) => ClassSchedule.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<void> removeScheduleFromCache(int scheduleId) async {
    final current = await loadCachedSchedules();
    final updated = current.where((item) => item.id != scheduleId).toList();
    await saveSchedules(updated);
  }

  // ===========================================================================
  // UNIT PDFs & STUDY CHECKPOINTS CACHE
  // ===========================================================================

  Future<void> saveUnitPdfs(List<UnitPdf> pdfs) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _pdfsKey,
      jsonEncode(pdfs.map((item) => item.toJson()).toList()),
    );
  }

  Future<List<UnitPdf>> loadCachedUnitPdfs() async {
    final prefs = await SharedPreferences.getInstance();
    final rawJson = prefs.getString(_pdfsKey);
    if (rawJson == null || rawJson.isEmpty) return [];

    final List<dynamic> decoded = jsonDecode(rawJson);
    return decoded
        .map((item) => UnitPdf.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  /// Update a PDF's "Where I Left Off" page and topic note locally even while offline.
  Future<void> updateUnitPdfCheckpointInCache({
    required int pdfId,
    required int lastPage,
    required String lastTopicNote,
  }) async {
    final current = await loadCachedUnitPdfs();
    final nowIso = DateTime.now().toIso8601String();
    final updated = current.map((pdf) {
      if (pdf.id == pdfId) {
        return pdf.copyWith(
          lastPage: lastPage,
          lastTopicNote: lastTopicNote,
          updatedAt: nowIso,
        );
      }
      return pdf;
    }).toList();
    await saveUnitPdfs(updated);
  }
}