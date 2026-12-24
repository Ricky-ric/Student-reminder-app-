// Language: Dart (Flutter)
// File: mobile/lib/services/api_service.dart
// Purpose: Offline-first service layer routing all CRUD operations to
//          LocalDatabase (sqflite) and local device storage.

import 'dart:io';
import 'dart:typed_data';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../models/assignment.dart';
import 'local_database.dart';

class ApiService {
  final LocalDatabase _db = LocalDatabase.instance;

  // Kept so existing constructors like ApiService(baseUrl: '...') don't break
  final String baseUrl;
  ApiService({this.baseUrl = ''});

  // ---------------------------------------------------------------------------
  // COURSES
  // ---------------------------------------------------------------------------

  Future<List<Course>> fetchCourses({bool includeDeleted = false}) async {
    final rows = await _db.getCourses(includeDeleted: includeDeleted);
    return rows.map((row) {
      return Course.fromJson({
        'id': row['id'],
        'course_code': row['course_code'],
        'unit_name': row['unit_name'],
        'is_deleted': row['is_deleted'] == 1,
        'contact_count': row['contact_count'] ?? 0,
        'pdf_count': row['pdf_count'] ?? 0,
      });
    }).toList();
  }

  Future<void> addCourse({
    required String courseCode,
    required String unitName,
  }) async {
    await _db.insertCourse(courseCode: courseCode, unitName: unitName);
  }

  Future<void> updateCourse({
    required int id,
    required String courseCode,
    required String unitName,
  }) async {
    await _db.updateCourse(id: id, courseCode: courseCode, unitName: unitName);
  }

  Future<void> moveCourseToTrash(int id) async {
    await _db.setCourseDeleted(id, true);
  }

  Future<void> restoreCourse(int id) async {
    await _db.setCourseDeleted(id, false);
  }

  Future<void> permanentlyDeleteCourse(int id) async {
    await _db.permanentlyDeleteCourse(id);
  }

  // ---------------------------------------------------------------------------
  // CONTACTS
  // ---------------------------------------------------------------------------

  Future<List<CourseContact>> fetchContacts({
    int? courseId,
    bool generalOnly = false,
  }) async {
    final rows = await _db.getContacts(
      courseId: courseId,
      generalOnly: generalOnly,
    );
    return rows.map((row) => CourseContact.fromJson(row)).toList();
  }

  Future<void> addContact({
    required String name,
    required String role,
    required String phone,
    int? courseId,
    String? email,
    String? officeHours,
  }) async {
    await _db.insertContact(
      name: name,
      role: role,
      phone: phone,
      courseId: courseId,
      email: email,
      officeHours: officeHours,
    );
  }

  Future<void> updateContact({
    required int id,
    required String name,
    required String role,
    required String phone,
    int? courseId,
    String? email,
    String? officeHours,
  }) async {
    await _db.updateContact(
      id: id,
      name: name,
      role: role,
      phone: phone,
      courseId: courseId,
      email: email,
      officeHours: officeHours,
    );
  }

  Future<void> deleteContact(int id) async {
    await _db.deleteContact(id);
  }

  // ---------------------------------------------------------------------------
  // ASSIGNMENTS
  // ---------------------------------------------------------------------------

  Future<List<Assignment>> fetchAssignments() async {
    final rows = await _db.getAssignments();
    return rows.map((row) {
      return Assignment.fromJson({
        ...row,
        'is_completed': row['is_completed'] == 1,
      });
    }).toList();
  }

  Future<void> addAssignment({
    required String courseCode,
    required String title,
    required DateTime dueDate,
    String notes = '',
  }) async {
    await _db.insertAssignment(
      courseCode: courseCode,
      title: title,
      dueDate: dueDate,
      notes: notes,
    );
  }

  Future<void> toggleAssignmentCompleted(int id, bool completed) async {
    await _db.toggleAssignmentCompleted(id, completed);
  }

  Future<void> deleteAssignment(int id) async {
    await _db.deleteAssignment(id);
  }

  // ---------------------------------------------------------------------------
  // SCHEDULES
  // ---------------------------------------------------------------------------

  Future<List<ClassSchedule>> fetchSchedules() async {
    final rows = await _db.getSchedules();
    return rows.map((row) => ClassSchedule.fromJson(row)).toList();
  }

  Future<void> addSchedule({
    required String courseCode,
    required String unitName,
    required String dayOfWeek,
    required String startTime,
    required String endTime,
    String venue = '',
    String lecturer = '',
    String venueType = 'Physical',
    String venueDetail = '',
    String entryType = 'Class',
  }) async {
    await _db.insertSchedule(
      courseCode: courseCode,
      unitName: unitName,
      dayOfWeek: dayOfWeek,
      startTime: startTime,
      endTime: endTime,
      venue: venue,
      lecturer: lecturer,
      venueType: venueType,
      venueDetail: venueDetail,
      entryType: entryType,
    );
  }

  Future<void> deleteSchedule(int id) async {
    await _db.deleteSchedule(id);
  }

  // ---------------------------------------------------------------------------
  // UNIT PDFs (Stored locally in app documents folder)
  // ---------------------------------------------------------------------------

  Future<List<UnitPdf>> fetchPdfs() async {
    final rows = await _db.getPdfs();
    return rows.map((row) => UnitPdf.fromJson(row)).toList();
  }

  Future<void> uploadPdf({
    int? courseId,
    required String courseCode,
    required String unitName,
    required String title,
    required int totalPages,
    required String fileName,
    required Uint8List fileBytes,
  }) async {
    final docsDir = await getApplicationDocumentsDirectory();
    final pdfDir = Directory(p.join(docsDir.path, 'unit_pdfs'));
    if (!await pdfDir.exists()) {
      await pdfDir.create(recursive: true);
    }

    final safeName = '${DateTime.now().millisecondsSinceEpoch}_$fileName';
    final filePath = p.join(pdfDir.path, safeName);
    await File(filePath).writeAsBytes(fileBytes, flush: true);

    await _db.insertPdf(
      courseId: courseId,
      courseCode: courseCode,
      unitName: unitName,
      title: title,
      fileName: fileName,
      localPath: filePath,
      totalPages: totalPages,
    );
  }

  Future<void> updatePdfCheckpoint({
    required int pdfId,
    required int lastPage,
    required String lastTopicNote,
  }) async {
    await _db.updatePdfCheckpoint(
      pdfId: pdfId,
      lastPage: lastPage,
      lastTopicNote: lastTopicNote,
    );
  }

  Future<void> deletePdf(int id, {String? localPath}) async {
    await _db.deletePdf(id);
    if (localPath != null && localPath.isNotEmpty) {
      final file = File(localPath);
      if (await file.exists()) {
        await file.delete();
      }
    }
  }
  Future<void> createAssignment({
    required String courseCode,
    required String title,
    required DateTime dueDate,
    String notes = '',
  }) =>
      addAssignment(
        courseCode: courseCode,
        title: title,
        dueDate: dueDate,
        notes: notes,
      );

  Future<void> markCompleted(int id, [bool completed = true]) =>
      toggleAssignmentCompleted(id, completed);

  Future<void> updateAssignment({
    required int id,
    required String courseCode,
    required String title,
    required DateTime dueDate,
    String notes = '',
  }) async {
    final db = await _db.database;
    await db.update(
      'assignments',
      {
        'course_code': courseCode.trim().toUpperCase(),
        'title': title.trim(),
        'due_date': dueDate.toIso8601String(),
        'notes': notes.trim(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> createSchedule({
    required String courseCode,
    required String unitName,
    required String dayOfWeek,
    required String startTime,
    required String endTime,
    String venue = '',
    String lecturer = '',
    String? venueType,
    String? venueDetail,
    String? entryType,
  }) =>
      addSchedule(
        courseCode: courseCode,
        unitName: unitName,
        dayOfWeek: dayOfWeek,
        startTime: startTime,
        endTime: endTime,
        venue: venueDetail ?? venue,
        lecturer: lecturer,
        venueType: venueType ?? 'Physical',
        venueDetail: venueDetail ?? venue,
        entryType: entryType ?? 'Class',
      );

  Future<void> updateSchedule({
    required int id,
    required String courseCode,
    required String unitName,
    required String dayOfWeek,
    required String startTime,
    required String endTime,
    String venue = '',
    String lecturer = '',
    String? venueType,
    String? venueDetail,
    String? entryType,
  }) async {
    final db = await _db.database;
    await db.update(
      'schedules',
      {
        'course_code': courseCode.trim().toUpperCase(),
        'unit_name': unitName.trim(),
        'day_of_week': dayOfWeek.trim(),
        'start_time': startTime.trim(),
        'end_time': endTime.trim(),
        'venue': (venueDetail ?? venue).trim(),
        if (venueType != null) 'venue_type': venueType.trim(),
        'venue_detail': (venueDetail ?? venue).trim(),
        if (entryType != null) 'entry_type': entryType.trim(),
        'lecturer': lecturer.trim(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<List<UnitPdf>> fetchUnitPdfs() => fetchPdfs();

  Future<void> uploadUnitPdf({
    int? courseId,
    required String courseCode,
    required String unitName,
    required String title,
    required int totalPages,
    required String fileName,
    required Uint8List fileBytes,
  }) =>
      uploadPdf(
        courseId: courseId,
        courseCode: courseCode,
        unitName: unitName,
        title: title,
        totalPages: totalPages,
        fileName: fileName,
        fileBytes: fileBytes,
      );

  Future<void> updateStudyProgress({
    required int pdfId,
    required int lastPage,
    required String lastTopicNote,
  }) =>
      updatePdfCheckpoint(
        pdfId: pdfId,
        lastPage: lastPage,
        lastTopicNote: lastTopicNote,
      );
}