// Language: Dart (Flutter)
// File: mobile/lib/services/local_database.dart
// Purpose: Offline-first local SQLite database for courses, contacts,
//          assignments, schedules, and unit PDFs.

import 'dart:async';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class LocalDatabase {
  LocalDatabase._();
  static final LocalDatabase instance = LocalDatabase._();

  static const _dbName = 'campus_reminder.db';
  static const _dbVersion = 2;

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDb();
    return _db!;
  }

  Future<Database> _initDb() async {
    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, _dbName);

    return openDatabase(
      path,
      version: _dbVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE courses (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        course_code TEXT NOT NULL,
        unit_name TEXT NOT NULL,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE contacts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        course_id INTEGER,
        name TEXT NOT NULL,
        role TEXT NOT NULL,
        phone TEXT NOT NULL,
        email TEXT,
        office_hours TEXT,
        FOREIGN KEY (course_id) REFERENCES courses(id) ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE assignments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        course_code TEXT NOT NULL,
        title TEXT NOT NULL,
        due_date TEXT NOT NULL,
        notes TEXT NOT NULL DEFAULT '',
        is_completed INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE schedules (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        course_code TEXT NOT NULL,
        unit_name TEXT NOT NULL DEFAULT '',
        day_of_week TEXT NOT NULL,
        start_time TEXT NOT NULL,
        end_time TEXT NOT NULL,
        venue TEXT NOT NULL DEFAULT '',
        venue_type TEXT NOT NULL DEFAULT 'Physical',
        venue_detail TEXT NOT NULL DEFAULT '',
        entry_type TEXT NOT NULL DEFAULT 'Class',
        lecturer TEXT NOT NULL DEFAULT ''
      )
    ''');

    await db.execute('''
      CREATE TABLE unit_pdfs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        course_id INTEGER,
        course_code TEXT NOT NULL,
        unit_name TEXT NOT NULL,
        title TEXT NOT NULL,
        file_name TEXT NOT NULL,
        local_path TEXT NOT NULL,
        total_pages INTEGER NOT NULL DEFAULT 1,
        last_page INTEGER NOT NULL DEFAULT 1,
        last_topic_note TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        FOREIGN KEY (course_id) REFERENCES courses(id) ON DELETE SET NULL
      )
    ''');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute(
        "ALTER TABLE schedules ADD COLUMN venue_type TEXT NOT NULL DEFAULT 'Physical'",
      );
      await db.execute(
        "ALTER TABLE schedules ADD COLUMN venue_detail TEXT NOT NULL DEFAULT ''",
      );
      await db.execute(
        "ALTER TABLE schedules ADD COLUMN entry_type TEXT NOT NULL DEFAULT 'Class'",
      );
      // Existing rows only have `venue`, so copy it into the detail column.
      await db.execute('UPDATE schedules SET venue_detail = venue');
    }
  }

  // ---------------------------------------------------------------------------
  // COURSES
  // ---------------------------------------------------------------------------

  Future<List<Map<String, Object?>>> getCourses({
    bool includeDeleted = false,
  }) async {
    final db = await database;
    final flag = includeDeleted ? 1 : 0;

    return db.rawQuery('''
      SELECT
        c.id,
        c.course_code,
        c.unit_name,
        c.is_deleted,
        c.created_at,
        (SELECT COUNT(*) FROM contacts ct WHERE ct.course_id = c.id) AS contact_count,
        (SELECT COUNT(*) FROM unit_pdfs pf WHERE pf.course_id = c.id) AS pdf_count
      FROM courses c
      WHERE c.is_deleted = ?
      ORDER BY c.course_code ASC
    ''', [flag]);
  }

  Future<int> insertCourse({
    required String courseCode,
    required String unitName,
  }) async {
    final db = await database;
    return db.insert('courses', {
      'course_code': courseCode.trim().toUpperCase(),
      'unit_name': unitName.trim(),
      'is_deleted': 0,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<int> updateCourse({
    required int id,
    required String courseCode,
    required String unitName,
  }) async {
    final db = await database;
    return db.update(
      'courses',
      {
        'course_code': courseCode.trim().toUpperCase(),
        'unit_name': unitName.trim(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> setCourseDeleted(int id, bool deleted) async {
    final db = await database;
    return db.update(
      'courses',
      {'is_deleted': deleted ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> permanentlyDeleteCourse(int id) async {
    final db = await database;
    return db.delete('courses', where: 'id = ?', whereArgs: [id]);
  }

  // ---------------------------------------------------------------------------
  // CONTACTS
  // ---------------------------------------------------------------------------

  Future<List<Map<String, Object?>>> getContacts({
    int? courseId,
    bool generalOnly = false,
  }) async {
    final db = await database;
    if (generalOnly) {
      return db.query(
        'contacts',
        where: 'course_id IS NULL',
        orderBy: 'name ASC',
      );
    }
    if (courseId != null) {
      return db.query(
        'contacts',
        where: 'course_id = ?',
        whereArgs: [courseId],
        orderBy: 'name ASC',
      );
    }
    return db.query('contacts', orderBy: 'name ASC');
  }

  Future<int> insertContact({
    required String name,
    required String role,
    required String phone,
    int? courseId,
    String? email,
    String? officeHours,
  }) async {
    final db = await database;
    return db.insert('contacts', {
      'course_id': courseId,
      'name': name.trim(),
      'role': role.trim(),
      'phone': phone.trim(),
      'email': (email ?? '').trim(),
      'office_hours': (officeHours ?? '').trim(),
    });
  }

  Future<int> updateContact({
    required int id,
    required String name,
    required String role,
    required String phone,
    int? courseId,
    String? email,
    String? officeHours,
  }) async {
    final db = await database;
    return db.update(
      'contacts',
      {
        'course_id': courseId,
        'name': name.trim(),
        'role': role.trim(),
        'phone': phone.trim(),
        'email': (email ?? '').trim(),
        'office_hours': (officeHours ?? '').trim(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteContact(int id) async {
    final db = await database;
    return db.delete('contacts', where: 'id = ?', whereArgs: [id]);
  }

  // ---------------------------------------------------------------------------
  // ASSIGNMENTS
  // ---------------------------------------------------------------------------

  Future<List<Map<String, Object?>>> getAssignments() async {
    final db = await database;
    return db.query('assignments', orderBy: 'due_date ASC');
  }

  Future<int> insertAssignment({
    required String courseCode,
    required String title,
    required DateTime dueDate,
    String notes = '',
  }) async {
    final db = await database;
    return db.insert('assignments', {
      'course_code': courseCode.trim().toUpperCase(),
      'title': title.trim(),
      'due_date': dueDate.toIso8601String(),
      'notes': notes.trim(),
      'is_completed': 0,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<int> toggleAssignmentCompleted(int id, bool completed) async {
    final db = await database;
    return db.update(
      'assignments',
      {'is_completed': completed ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteAssignment(int id) async {
    final db = await database;
    return db.delete('assignments', where: 'id = ?', whereArgs: [id]);
  }

  // ---------------------------------------------------------------------------
  // SCHEDULES
  // ---------------------------------------------------------------------------

  Future<List<Map<String, Object?>>> getSchedules() async {
    final db = await database;
    return db.query('schedules', orderBy: 'day_of_week ASC, start_time ASC');
  }

  Future<int> insertSchedule({
    required String courseCode,
    required String unitName,
    required String dayOfWeek,
    required String startTime,
    required String endTime,
    String venue = '',
    String venueType = 'Physical',
    String venueDetail = '',
    String entryType = 'Class',
    String lecturer = '',
  }) async {
    final db = await database;
    return db.insert('schedules', {
      'course_code': courseCode.trim().toUpperCase(),
      'unit_name': unitName.trim(),
      'day_of_week': dayOfWeek.trim(),
      'start_time': startTime.trim(),
      'end_time': endTime.trim(),
      'venue': venue.trim(),
      'venue_type': venueType.trim(),
      'venue_detail':
          venueDetail.trim().isEmpty ? venue.trim() : venueDetail.trim(),
      'entry_type': entryType.trim(),
      'lecturer': lecturer.trim(),
    });
  }

  Future<int> deleteSchedule(int id) async {
    final db = await database;
    return db.delete('schedules', where: 'id = ?', whereArgs: [id]);
  }

  // ---------------------------------------------------------------------------
  // UNIT PDFs
  // ---------------------------------------------------------------------------

  Future<List<Map<String, Object?>>> getPdfs() async {
    final db = await database;
    return db.query('unit_pdfs', orderBy: 'created_at DESC');
  }

  Future<int> insertPdf({
    int? courseId,
    required String courseCode,
    required String unitName,
    required String title,
    required String fileName,
    required String localPath,
    required int totalPages,
  }) async {
    final db = await database;
    return db.insert('unit_pdfs', {
      'course_id': courseId,
      'course_code': courseCode.trim().toUpperCase(),
      'unit_name': unitName.trim(),
      'title': title.trim(),
      'file_name': fileName,
      'local_path': localPath,
      'total_pages': totalPages,
      'last_page': 1,
      'last_topic_note': '',
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<int> updatePdfCheckpoint({
    required int pdfId,
    required int lastPage,
    required String lastTopicNote,
  }) async {
    final db = await database;
    return db.update(
      'unit_pdfs',
      {
        'last_page': lastPage,
        'last_topic_note': lastTopicNote.trim(),
      },
      where: 'id = ?',
      whereArgs: [pdfId],
    );
  }

  Future<int> deletePdf(int id) async {
    final db = await database;
    return db.delete('unit_pdfs', where: 'id = ?', whereArgs: [id]);
  }
}