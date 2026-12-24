// Language: Dart (Flutter)
// File: mobile/lib/models/assignment.dart
// Purpose: Data models for Assignment, ClassSchedule, UnitPdf, and ChatReply,
//          all equipped with fromJson() and toJson() for full offline disk caching.

class Assignment {
  final int id;
  final String courseCode;
  final String title;
  final DateTime dueDate;
  final String notes;
  final bool isCompleted;
  final String createdAt;

  Assignment({
    required this.id,
    required this.courseCode,
    required this.title,
    required this.dueDate,
    this.notes = '',
    this.isCompleted = false,
    this.createdAt = '',
  });

  factory Assignment.fromJson(Map<String, dynamic> json) {
    return Assignment(
      id: json['id'] as int,
      courseCode: (json['course_code'] ?? '') as String,
      title: (json['title'] ?? '') as String,
      dueDate: DateTime.tryParse((json['due_date'] ?? '').toString()) ??
          DateTime.now(),
      notes: (json['notes'] ?? '') as String,
      isCompleted: json['is_completed'] == true || json['is_completed'] == 1,
      createdAt: (json['created_at'] ?? '') as String,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'course_code': courseCode,
      'title': title,
      'due_date': dueDate.toIso8601String(),
      'notes': notes,
      'is_completed': isCompleted,
      'created_at': createdAt,
    };
  }

  Assignment copyWith({
    int? id,
    String? courseCode,
    String? title,
    DateTime? dueDate,
    String? notes,
    bool? isCompleted,
    String? createdAt,
  }) {
    return Assignment(
      id: id ?? this.id,
      courseCode: courseCode ?? this.courseCode,
      title: title ?? this.title,
      dueDate: dueDate ?? this.dueDate,
      notes: notes ?? this.notes,
      isCompleted: isCompleted ?? this.isCompleted,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

class ClassSchedule {
  final int id;
  final String courseCode;
  final String unitName;
  final String dayOfWeek;
  final String startTime;
  final String endTime;
  final String venue;
  final String venueType;
  final String venueDetail;
  final String entryType;
  final String lecturer;

  ClassSchedule({
    required this.id,
    required this.courseCode,
    this.unitName = '',
    required this.dayOfWeek,
    required this.startTime,
    required this.endTime,
    this.venue = '',
    this.venueType = 'Physical',
    this.venueDetail = '',
    this.entryType = 'Class',
    this.lecturer = '',
  });

  factory ClassSchedule.fromJson(Map<String, dynamic> json) {
    final v = (json['venue'] ?? '') as String;
    return ClassSchedule(
      id: json['id'] as int,
      courseCode: (json['course_code'] ?? '') as String,
      unitName: (json['unit_name'] ?? '') as String,
      dayOfWeek: (json['day_of_week'] ?? '') as String,
      startTime: (json['start_time'] ?? '') as String,
      endTime: (json['end_time'] ?? '') as String,
      venue: v,
      venueType: (json['venue_type'] ?? 'Physical') as String,
      venueDetail: (json['venue_detail'] ?? v) as String,
      entryType: (json['entry_type'] ?? 'Class') as String,
      lecturer: (json['lecturer'] ?? '') as String,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'course_code': courseCode,
      'unit_name': unitName,
      'day_of_week': dayOfWeek,
      'start_time': startTime,
      'end_time': endTime,
      'venue': venue,
      'venue_type': venueType,
      'venue_detail': venueDetail,
      'entry_type': entryType,
      'lecturer': lecturer,
    };
  }
}

class UnitPdf {
  final int id;
  final String courseCode;
  final String unitName;
  final String title;
  final String storedFilename;
  final String fileUrl;
  final int lastPage;
  final int totalPages;
  final String lastTopicNote;
  final String updatedAt;

  UnitPdf({
    required this.id,
    required this.courseCode,
    this.unitName = '',
    required this.title,
    this.storedFilename = '',
    this.fileUrl = '',
    this.lastPage = 1,
    this.totalPages = 1,
    this.lastTopicNote = '',
    this.updatedAt = '',
  });

  factory UnitPdf.fromJson(Map<String, dynamic> json) {
    return UnitPdf(
      id: json['id'] as int,
      courseCode: (json['course_code'] ?? '') as String,
      unitName: (json['unit_name'] ?? '') as String,
      title: (json['title'] ?? '') as String,
      storedFilename:
          (json['stored_filename'] ?? json['file_name'] ?? '') as String,
      fileUrl: (json['file_url'] ?? json['local_path'] ?? '') as String,
      lastPage: (json['last_page'] ?? 1) as int,
      totalPages: (json['total_pages'] ?? 1) as int,
      lastTopicNote: (json['last_topic_note'] ?? '') as String,
      updatedAt: (json['updated_at'] ?? json['created_at'] ?? '') as String,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'course_code': courseCode,
      'unit_name': unitName,
      'title': title,
      'stored_filename': storedFilename,
      'file_url': fileUrl,
      'last_page': lastPage,
      'total_pages': totalPages,
      'last_topic_note': lastTopicNote,
      'updated_at': updatedAt,
    };
  }

  UnitPdf copyWith({
    int? id,
    String? courseCode,
    String? unitName,
    String? title,
    String? storedFilename,
    String? fileUrl,
    int? lastPage,
    int? totalPages,
    String? lastTopicNote,
    String? updatedAt,
  }) {
    return UnitPdf(
      id: id ?? this.id,
      courseCode: courseCode ?? this.courseCode,
      unitName: unitName ?? this.unitName,
      title: title ?? this.title,
      storedFilename: storedFilename ?? this.storedFilename,
      fileUrl: fileUrl ?? this.fileUrl,
      lastPage: lastPage ?? this.lastPage,
      totalPages: totalPages ?? this.totalPages,
      lastTopicNote: lastTopicNote ?? this.lastTopicNote,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class Course {
  final int id;
  final String courseCode;
  final String unitName;
  final bool isDeleted;
  final int contactCount;
  final int pdfCount;

  Course({
    required this.id,
    required this.courseCode,
    required this.unitName,
    this.isDeleted = false,
    this.contactCount = 0,
    this.pdfCount = 0,
  });

  factory Course.fromJson(Map<String, dynamic> json) {
    return Course(
      id: json['id'] as int,
      courseCode: (json['course_code'] ?? '') as String,
      unitName: (json['unit_name'] ?? '') as String,
      isDeleted: json['is_deleted'] == true || json['is_deleted'] == 1,
      contactCount: (json['contact_count'] ?? 0) as int,
      pdfCount: (json['pdf_count'] ?? 0) as int,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'course_code': courseCode,
      'unit_name': unitName,
      'is_deleted': isDeleted,
      'contact_count': contactCount,
      'pdf_count': pdfCount,
    };
  }
}

class CourseContact {
  final int id;
  final int? courseId;
  final String name;
  final String role;
  final String phone;
  final String email;
  final String officeHours;

  CourseContact({
    required this.id,
    this.courseId,
    required this.name,
    required this.role,
    required this.phone,
    this.email = '',
    this.officeHours = '',
  });

  factory CourseContact.fromJson(Map<String, dynamic> json) {
    return CourseContact(
      id: json['id'] as int,
      courseId: json['course_id'] as int?,
      name: (json['name'] ?? '') as String,
      role: (json['role'] ?? '') as String,
      phone: (json['phone'] ?? '') as String,
      email: (json['email'] ?? '') as String,
      officeHours: (json['office_hours'] ?? '') as String,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'course_id': courseId,
      'name': name,
      'role': role,
      'phone': phone,
      'email': email,
      'office_hours': officeHours,
    };
  }
}