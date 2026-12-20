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

  Assignment({
    required this.id,
    required this.courseCode,
    required this.title,
    required this.dueDate,
    required this.notes,
    required this.isCompleted,
  });

  factory Assignment.fromJson(Map<String, dynamic> json) {
    return Assignment(
      id: json['id'] as int,
      courseCode: (json['course_code'] ?? '') as String,
      title: (json['title'] ?? '') as String,
      dueDate: DateTime.parse(json['due_date'] as String),
      notes: (json['notes'] ?? '') as String,
      isCompleted: (json['is_completed'] ?? false) as bool,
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
    };
  }
}

class ClassSchedule {
  final int id;
  final String courseCode;
  final String unitName;
  final String dayOfWeek;
  final String startTime;
  final String endTime;
  final String venueType; // "Lab", "Physical", or "Online"
  final String venueDetail;
  final String entryType;

  ClassSchedule({
    required this.id,
    required this.courseCode,
    required this.unitName,
    required this.dayOfWeek,
    required this.startTime,
    required this.endTime,
    required this.venueType,
    required this.venueDetail,
    this.entryType = 'Class',
  });

  factory ClassSchedule.fromJson(Map<String, dynamic> json) {
    return ClassSchedule(
      id: json['id'] as int,
      courseCode: (json['course_code'] ?? '') as String,
      unitName: (json['unit_name'] ?? '') as String,
      dayOfWeek: (json['day_of_week'] ?? '') as String,
      startTime: (json['start_time'] ?? '') as String,
      endTime: (json['end_time'] ?? '') as String,
      venueType: (json['venue_type'] ?? 'Physical') as String,
      venueDetail: (json['venue_detail'] ?? '') as String,
      entryType: (json['entry_type'] ?? 'Class') as String,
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
      'venue_type': venueType,
      'venue_detail': venueDetail,
      'entry_type': entryType,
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
    required this.unitName,
    required this.title,
    required this.storedFilename,
    required this.fileUrl,
    required this.lastPage,
    required this.totalPages,
    required this.lastTopicNote,
    required this.updatedAt,
  });

  factory UnitPdf.fromJson(Map<String, dynamic> json) {
    return UnitPdf(
      id: json['id'] as int,
      courseCode: (json['course_code'] ?? '') as String,
      unitName: (json['unit_name'] ?? '') as String,
      title: (json['title'] ?? '') as String,
      storedFilename: (json['stored_filename'] ?? '') as String,
      fileUrl: (json['file_url'] ?? '') as String,
      lastPage: (json['last_page'] ?? 1) as int,
      totalPages: (json['total_pages'] ?? 0) as int,
      lastTopicNote: (json['last_topic_note'] ?? 'Not started yet') as String,
      updatedAt: (json['updated_at'] ?? '') as String,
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

  /// Creates an updated copy when logging a study checkpoint offline.
  UnitPdf copyWith({
    int? lastPage,
    String? lastTopicNote,
    String? updatedAt,
  }) {
    return UnitPdf(
      id: id,
      courseCode: courseCode,
      unitName: unitName,
      title: title,
      storedFilename: storedFilename,
      fileUrl: fileUrl,
      lastPage: lastPage ?? this.lastPage,
      totalPages: totalPages,
      lastTopicNote: lastTopicNote ?? this.lastTopicNote,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class ChatReply {
  final String reply;
  final bool syncRequired;
  final List<String> toolsCalled;

  ChatReply({
    required this.reply,
    required this.syncRequired,
    required this.toolsCalled,
  });

  factory ChatReply.fromJson(Map<String, dynamic> json) {
    return ChatReply(
      reply: (json['reply'] ?? '') as String,
      syncRequired: (json['sync_required'] ?? false) as bool,
      toolsCalled: List<String>.from(json['tools_called'] ?? []),
    );
  }
}