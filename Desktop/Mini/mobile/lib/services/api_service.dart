// Language: Dart (Flutter)
// Package: http, dart:convert, dart:typed_data
// File: mobile/lib/services/api_service.dart
// Purpose: Communicates with FastAPI on port 8001 (or LAN/cloud URL) for Assignments,
//          Class Schedules, Unit PDF uploads/checkpoints, and Gemini AI Study Assistant chat.

import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../models/assignment.dart';

class ApiService {
  // IMPORTANT FOR ANDROID PHONE APK:
  // Replace 192.168.1.100 with your Windows PC's IPv4 address from `ipconfig`
  // (or your Render HTTPS URL once deployed).
  static const String baseUrl = 'http://192.168.2.101:8001';

  // ===========================================================================
  // ASSIGNMENTS & STUDY REMINDERS
  // ===========================================================================

  Future<List<Assignment>> fetchAssignments({bool includeCompleted = false}) async {
    final uri = Uri.parse(
      '$baseUrl/assignments?include_completed=$includeCompleted',
    );
    final response = await http.get(uri).timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw Exception('Failed to load assignments (${response.statusCode})');
    }

    final Map<String, dynamic> body = jsonDecode(response.body);
    final List<dynamic> items = body['assignments'] ?? [];
    return items.map((item) => Assignment.fromJson(item)).toList();
  }

  Future<void> createAssignment({
    required String courseCode,
    required String title,
    required DateTime dueDate,
    String notes = '',
  }) async {
    final uri = Uri.parse('$baseUrl/assignments');
    final response = await http
        .post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'course_code': courseCode,
            'title': title,
            'due_date': dueDate.toIso8601String(),
            'notes': notes,
          }),
        )
        .timeout(const Duration(seconds: 15));

    if (response.statusCode != 201) {
      throw Exception('Failed to create assignment (${response.statusCode})');
    }
  }

  Future<void> markCompleted(int assignmentId) async {
    final uri = Uri.parse('$baseUrl/assignments/$assignmentId/complete');
    final response = await http.patch(uri).timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw Exception('Failed to update assignment (${response.statusCode})');
    }
  }
Future<void> updateAssignment({
    required int id,
    required String courseCode,
    required String title,
    required DateTime dueDate,
    String notes = '',
  }) async {
    final uri = Uri.parse('$baseUrl/assignments/$id');
    final response = await http
        .put(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'course_code': courseCode,
            'title': title,
            'due_date': dueDate.toIso8601String(),
            'notes': notes,
          }),
        )
        .timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw Exception('Failed to update assignment (${response.statusCode})');
    }
  }

  Future<void> deleteAssignment(int assignmentId) async {
    final uri = Uri.parse('$baseUrl/assignments/$assignmentId');
    final response = await http.delete(uri).timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw Exception('Failed to delete assignment (${response.statusCode})');
    }
  }
  // ===========================================================================
  // CLASS SCHEDULES (LECTURES, LABS, AND ONLINE SESSIONS)
  // ===========================================================================

  Future<List<ClassSchedule>> fetchSchedules({String dayOfWeek = ''}) async {
    final uri = Uri.parse('$baseUrl/schedules?day_of_week=$dayOfWeek');
    final response = await http.get(uri).timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw Exception('Failed to load class schedule (${response.statusCode})');
    }

    final Map<String, dynamic> body = jsonDecode(response.body);
    final List<dynamic> items = body['schedules'] ?? [];
    return items.map((item) => ClassSchedule.fromJson(item)).toList();
  }

  Future<void> createSchedule({
    required String courseCode,
    required String unitName,
    required String dayOfWeek,
    required String startTime,
    required String endTime,
    required String venueType,
    String venueDetail = '',
    String entryType = 'Class',
  }) async {
    final uri = Uri.parse('$baseUrl/schedules');
    final response = await http
        .post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'course_code': courseCode,
            'unit_name': unitName,
            'day_of_week': dayOfWeek,
            'start_time': startTime,
            'end_time': endTime,
            'venue_type': venueType,
            'venue_detail': venueDetail,
            'entry_type': entryType,
          }),
        )
        .timeout(const Duration(seconds: 15));

    if (response.statusCode != 201) {
      throw Exception('Failed to save class schedule (${response.statusCode})');
    }
  }
Future<void> updateSchedule({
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
    final uri = Uri.parse('$baseUrl/schedules/$id');
    final response = await http
        .put(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'course_code': courseCode,
            'unit_name': unitName,
            'day_of_week': dayOfWeek,
            'start_time': startTime,
            'end_time': endTime,
            'venue_type': venueType,
            'venue_detail': venueDetail,
            'entry_type': entryType,
          }),
        )
        .timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw Exception('Failed to update class schedule (${response.statusCode})');
    }
  }
  Future<void> deleteSchedule(int scheduleId) async {
    final uri = Uri.parse('$baseUrl/schedules/$scheduleId');
    final response = await http.delete(uri).timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw Exception('Failed to delete class schedule (${response.statusCode})');
    }
  }

  // ===========================================================================
  // UNIT PDFs & "WHERE I LEFT OFF" STUDY CHECKPOINTS
  // ===========================================================================

  Future<List<UnitPdf>> fetchUnitPdfs({String courseCode = ''}) async {
    final uri = Uri.parse('$baseUrl/pdfs?course_code=$courseCode');
    final response = await http.get(uri).timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw Exception('Failed to load unit PDFs (${response.statusCode})');
    }

    final Map<String, dynamic> body = jsonDecode(response.body);
    final List<dynamic> items = body['pdfs'] ?? [];
    return items.map((item) => UnitPdf.fromJson(item)).toList();
  }

  Future<void> uploadUnitPdf({
    required String courseCode,
    required String unitName,
    required String title,
    required int totalPages,
    required String fileName,
    required Uint8List fileBytes,
  }) async {
    final uri = Uri.parse('$baseUrl/pdfs/upload');
    final request = http.MultipartRequest('POST', uri)
      ..fields['course_code'] = courseCode
      ..fields['unit_name'] = unitName
      ..fields['title'] = title
      ..fields['total_pages'] = totalPages.toString()
      ..files.add(
        http.MultipartFile.fromBytes(
          'file',
          fileBytes,
          filename: fileName,
        ),
      );

    final streamedResponse =
        await request.send().timeout(const Duration(seconds: 30));
    if (streamedResponse.statusCode != 201) {
      final respBody = await streamedResponse.stream.bytesToString();
      throw Exception('PDF upload failed (${streamedResponse.statusCode}): $respBody');
    }
  }

  Future<void> updateStudyProgress({
    required int pdfId,
    required int lastPage,
    required String lastTopicNote,
  }) async {
    final uri = Uri.parse('$baseUrl/pdfs/$pdfId/progress');
    final response = await http
        .patch(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'last_page': lastPage,
            'last_topic_note': lastTopicNote,
          }),
        )
        .timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw Exception('Failed to save study checkpoint (${response.statusCode})');
    }
  }

  // ===========================================================================
  // AI STUDY ASSISTANT CHAT
  // ===========================================================================

  Future<ChatReply> sendChatMessage(String message) async {
    final uri = Uri.parse('$baseUrl/chat');
    final response = await http
        .post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'message': message}),
        )
        .timeout(const Duration(seconds: 30));

    if (response.statusCode != 200) {
      throw Exception('Assistant error (${response.statusCode}): ${response.body}');
    }

    final Map<String, dynamic> body = jsonDecode(response.body);
    return ChatReply.fromJson(body);
  }
// ---------- Courses & Trash API ----------

  Future<List<Course>> fetchCourses({bool includeDeleted = false}) async {
    final uri = Uri.parse('$baseUrl/courses?include_deleted=$includeDeleted');
    final response = await http.get(uri);
    if (response.statusCode != 200) {
      throw Exception('Failed to load courses (${response.statusCode})');
    }
    final List<dynamic> data = jsonDecode(response.body);
    return data.map((e) => Course.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<Course> addCourse({
    required String courseCode,
    required String unitName,
  }) async {
    final uri = Uri.parse('$baseUrl/courses');
    final response = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'course_code': courseCode,
        'unit_name': unitName,
      }),
    );
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception('Failed to add course (${response.statusCode}): ${response.body}');
    }
    return Course.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<Course> updateCourse({
    required int id,
    required String courseCode,
    required String unitName,
  }) async {
    final uri = Uri.parse('$baseUrl/courses/$id');
    final response = await http.put(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'course_code': courseCode,
        'unit_name': unitName,
      }),
    );
    if (response.statusCode != 200) {
      throw Exception('Failed to update course (${response.statusCode}): ${response.body}');
    }
    return Course.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<void> moveCourseToTrash(int courseId) async {
    final uri = Uri.parse('$baseUrl/courses/$courseId');
    final response = await http.delete(uri);
    if (response.statusCode != 200) {
      throw Exception('Failed to move course to Trash (${response.statusCode})');
    }
  }

  Future<void> restoreCourse(int courseId) async {
    final uri = Uri.parse('$baseUrl/courses/$courseId/restore');
    final response = await http.post(uri);
    if (response.statusCode != 200) {
      throw Exception('Failed to restore course (${response.statusCode})');
    }
  }

  Future<void> permanentlyDeleteCourse(int courseId) async {
    final uri = Uri.parse('$baseUrl/courses/$courseId/permanent');
    final response = await http.delete(uri);
    if (response.statusCode != 200) {
      throw Exception('Failed to permanently delete course (${response.statusCode})');
    }
  }

  // ---------- Contacts API ----------

  Future<List<CourseContact>> fetchContacts({
    int? courseId,
    bool generalOnly = false,
  }) async {
    final params = <String, String>{};
    if (generalOnly) {
      params['general_only'] = 'true';
    } else if (courseId != null) {
      params['course_id'] = '$courseId';
    }
    final uri = Uri.parse('$baseUrl/contacts').replace(
      queryParameters: params.isEmpty ? null : params,
    );
    final response = await http.get(uri);
    if (response.statusCode != 200) {
      throw Exception('Failed to load contacts (${response.statusCode})');
    }
    final List<dynamic> data = jsonDecode(response.body);
    return data
        .map((e) => CourseContact.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<CourseContact> addContact({
    required String name,
    required String role,
    required String phone,
    int? courseId,
    String email = '',
    String officeHours = '',
  }) async {
    final uri = Uri.parse('$baseUrl/contacts');
    final response = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'name': name,
        'role': role,
        'phone': phone,
        'course_id': courseId,
        'email': email,
        'office_hours': officeHours,
      }),
    );
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception('Failed to add contact (${response.statusCode})');
    }
    return CourseContact.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<CourseContact> updateContact({
    required int id,
    required String name,
    required String role,
    required String phone,
    int? courseId,
    String email = '',
    String officeHours = '',
  }) async {
    final uri = Uri.parse('$baseUrl/contacts/$id');
    final response = await http.put(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'name': name,
        'role': role,
        'phone': phone,
        'course_id': courseId,
        'email': email,
        'office_hours': officeHours,
      }),
    );
    if (response.statusCode != 200) {
      throw Exception('Failed to update contact (${response.statusCode})');
    }
    return CourseContact.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<void> deleteContact(int contactId) async {
    final uri = Uri.parse('$baseUrl/contacts/$contactId');
    final response = await http.delete(uri);
    if (response.statusCode != 200) {
      throw Exception('Failed to delete contact (${response.statusCode})');
    }
  }  
}