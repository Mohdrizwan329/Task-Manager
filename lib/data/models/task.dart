import 'package:cloud_firestore/cloud_firestore.dart';

import 'task_priority.dart';

/// A single task.
///
/// The model carries three groups of data:
///  * user content — [title], [description], [priority], [dueDate]
///  * lifecycle — [isCompleted], [createdAt], [updatedAt]
///  * sync bookkeeping — [isSynced], [isDeleted]
///
/// Sync bookkeeping is persisted locally only; it is never written to
/// Firestore, which always holds the "clean" representation of a task.
class Task {
  const Task({
    required this.id,
    required this.title,
    required this.description,
    required this.priority,
    required this.dueDate,
    required this.isCompleted,
    required this.createdAt,
    required this.updatedAt,
    this.isSynced = false,
    this.isDeleted = false,
  });

  final String id;
  final String title;
  final String description;
  final TaskPriority priority;
  final DateTime? dueDate;
  final bool isCompleted;
  final DateTime createdAt;

  /// Last local mutation time. Drives last-write-wins conflict resolution.
  final DateTime updatedAt;

  /// `false` while the row still has changes that Firestore has not accepted.
  final bool isSynced;

  /// Tombstone flag: the row is hidden from the UI and waits to be deleted
  /// remotely. Once Firestore confirms, the row is purged locally.
  final bool isDeleted;

  bool get isOverdue {
    final due = dueDate;
    if (due == null || isCompleted) return false;
    return due.isBefore(DateTime.now());
  }

  bool get isDueToday {
    final due = dueDate;
    if (due == null) return false;
    final now = DateTime.now();
    return due.year == now.year && due.month == now.month && due.day == now.day;
  }

  Task copyWith({
    String? title,
    String? description,
    TaskPriority? priority,
    DateTime? dueDate,
    bool clearDueDate = false,
    bool? isCompleted,
    DateTime? updatedAt,
    bool? isSynced,
    bool? isDeleted,
  }) {
    return Task(
      id: id,
      title: title ?? this.title,
      description: description ?? this.description,
      priority: priority ?? this.priority,
      dueDate: clearDueDate ? null : (dueDate ?? this.dueDate),
      isCompleted: isCompleted ?? this.isCompleted,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isSynced: isSynced ?? this.isSynced,
      isDeleted: isDeleted ?? this.isDeleted,
    );
  }

  // --------------------------------------------------------------------- //
  // JSON (local storage) — fully self describing, including sync metadata.
  // --------------------------------------------------------------------- //

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'priority': priority.name,
        'dueDate': dueDate?.toIso8601String(),
        'isCompleted': isCompleted,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'isSynced': isSynced,
        'isDeleted': isDeleted,
      };

  factory Task.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now();
    return Task(
      id: json['id'] as String,
      title: (json['title'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      priority: TaskPriority.fromName(json['priority'] as String?),
      dueDate: _parseDate(json['dueDate']),
      isCompleted: (json['isCompleted'] as bool?) ?? false,
      createdAt: _parseDate(json['createdAt']) ?? now,
      updatedAt: _parseDate(json['updatedAt']) ?? now,
      isSynced: (json['isSynced'] as bool?) ?? false,
      isDeleted: (json['isDeleted'] as bool?) ?? false,
    );
  }

  // --------------------------------------------------------------------- //
  // Firestore — Timestamps instead of ISO strings, no local-only fields.
  // --------------------------------------------------------------------- //

  Map<String, dynamic> toFirestore() => {
        'title': title,
        'description': description,
        'priority': priority.name,
        'dueDate': dueDate == null ? null : Timestamp.fromDate(dueDate!),
        'isCompleted': isCompleted,
        'createdAt': Timestamp.fromDate(createdAt),
        'updatedAt': Timestamp.fromDate(updatedAt),
      };

  factory Task.fromFirestore(String id, Map<String, dynamic> data) {
    final now = DateTime.now();
    return Task(
      id: id,
      title: (data['title'] as String?) ?? '',
      description: (data['description'] as String?) ?? '',
      priority: TaskPriority.fromName(data['priority'] as String?),
      dueDate: _parseDate(data['dueDate']),
      isCompleted: (data['isCompleted'] as bool?) ?? false,
      createdAt: _parseDate(data['createdAt']) ?? now,
      updatedAt: _parseDate(data['updatedAt']) ?? now,
      isSynced: true,
      isDeleted: false,
    );
  }

  /// Accepts Firestore [Timestamp]s, ISO-8601 strings and epoch millis so a
  /// document written by another client/platform never crashes parsing.
  static DateTime? _parseDate(Object? value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Task &&
          other.id == id &&
          other.title == title &&
          other.description == description &&
          other.priority == priority &&
          other.dueDate == dueDate &&
          other.isCompleted == isCompleted &&
          other.createdAt == createdAt &&
          other.updatedAt == updatedAt &&
          other.isSynced == isSynced &&
          other.isDeleted == isDeleted;

  @override
  int get hashCode => Object.hash(id, title, description, priority, dueDate,
      isCompleted, createdAt, updatedAt, isSynced, isDeleted);

  @override
  String toString() => 'Task($id, "$title", synced: $isSynced)';
}
