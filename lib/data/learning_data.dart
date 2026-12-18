import 'package:flutter/material.dart';

import 'utbk_subject.dart';

class StudyTask {
  StudyTask({
    required this.id,
    this.remoteId,
    required this.title,
    required this.course,
    required this.scheduledAt,
    required this.durationMinutes,
    required this.priority,
    required this.notes,
    this.done = false,
    this.reminderEnabled = false,
    this.auto = false,
    this.abandons = const [],
  });

  final int id;
  final String? remoteId;
  String title;
  String course;
  DateTime scheduledAt;
  int durationMinutes;
  String priority;
  String notes;
  bool done;
  bool reminderEnabled;

  /// true bila dibuat otomatis oleh planner UTBK.
  final bool auto;

  /// Riwayat sesi yang ditinggalkan (urut dari yang paling lama).
  final List<AbandonRecord> abandons;

  AbandonRecord? get lastAbandon => abandons.isEmpty ? null : abandons.last;

  StudyTask copyWith({bool? done, List<AbandonRecord>? abandons}) => StudyTask(
    id: id,
    remoteId: remoteId,
    title: title,
    course: course,
    scheduledAt: scheduledAt,
    durationMinutes: durationMinutes,
    priority: priority,
    notes: notes,
    done: done ?? this.done,
    reminderEnabled: reminderEnabled,
    auto: auto,
    abandons: abandons ?? this.abandons,
  );

  static List<AbandonRecord> _parseAbandons(Object? raw) => raw is List
      ? raw
            .whereType<Map>()
            .map((item) => AbandonRecord.fromJson(Map<String, dynamic>.from(item)))
            .toList()
      : const [];

  UtbkSubject? get subject => UtbkSubject.fromCourse(course);

  String get day {
    const days = [
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu',
      'Minggu',
    ];
    return days[scheduledAt.weekday - 1];
  }

  String get time =>
      '${scheduledAt.hour.toString().padLeft(2, '0')}.${scheduledAt.minute.toString().padLeft(2, '0')}';

  String get duration => '$durationMinutes menit';

  IconData get icon => subject?.icon ?? Icons.menu_book_rounded;

  Color get color => subject?.color ?? const Color(0xFF4150A7);

  Color get tint => subject?.tint ?? const Color(0xFFDDF4E7);

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'course': course,
    'scheduledAt': scheduledAt.toIso8601String(),
    'durationMinutes': durationMinutes,
    'priority': priority,
    'notes': notes,
    'done': done,
    'reminderEnabled': reminderEnabled,
    'auto': auto,
    'abandons': abandons.map((item) => item.toJson()).toList(),
  };

  factory StudyTask.fromJson(Map<String, dynamic> json) => StudyTask(
    id: json['id'] as int,
    title: json['title'] as String,
    course: json['course'] as String,
    scheduledAt: DateTime.parse(json['scheduledAt'] as String),
    durationMinutes: json['durationMinutes'] as int,
    priority: json['priority'] as String,
    notes: json['notes'] as String? ?? '',
    done: json['done'] as bool? ?? false,
    reminderEnabled: json['reminderEnabled'] as bool? ?? false,
    auto: json['auto'] as bool? ?? false,
    abandons: _parseAbandons(json['abandons']),
  );

  factory StudyTask.fromFirestore(
    String documentId,
    Map<String, dynamic> json,
  ) => StudyTask(
    id: json['id'] as int? ?? documentId.hashCode & 0x7fffffff,
    remoteId: documentId,
    title: json['title'] as String,
    course: json['course'] as String,
    scheduledAt: DateTime.parse(json['scheduledAt'] as String),
    durationMinutes: json['durationMinutes'] as int,
    priority: json['priority'] as String,
    notes: json['notes'] as String? ?? '',
    done: json['done'] as bool? ?? false,
    reminderEnabled: json['reminderEnabled'] as bool? ?? false,
    auto: json['auto'] as bool? ?? false,
    abandons: _parseAbandons(json['abandons']),
  );
}

/// Satu kali sesi misi yang tidak diselesaikan.
class AbandonRecord {
  const AbandonRecord({
    required this.at,
    required this.studiedSeconds,
    required this.reason,
  });

  final DateTime at;
  final int studiedSeconds;
  final String reason;

  Map<String, dynamic> toJson() => {
    'at': at.toIso8601String(),
    'studiedSeconds': studiedSeconds,
    'reason': reason,
  };

  factory AbandonRecord.fromJson(Map<String, dynamic> json) => AbandonRecord(
    at: DateTime.parse(json['at'] as String),
    studiedSeconds: json['studiedSeconds'] as int? ?? 0,
    reason: json['reason'] as String? ?? 'Ditinggalkan',
  );
}
