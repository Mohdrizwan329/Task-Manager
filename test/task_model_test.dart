import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:taskmanager/data/models/task.dart';
import 'package:taskmanager/data/models/task_priority.dart';

Task buildTask({
  String id = 'task-1',
  DateTime? dueDate,
  bool isCompleted = false,
}) {
  final created = DateTime(2026, 8, 1, 9, 30);
  return Task(
    id: id,
    title: 'Write the report',
    description: 'Cover Q3 numbers',
    priority: TaskPriority.high,
    dueDate: dueDate,
    isCompleted: isCompleted,
    createdAt: created,
    updatedAt: created,
  );
}

void main() {
  group('Task serialization', () {
    test('survives a toJson/fromJson round trip', () {
      final task = buildTask(dueDate: DateTime(2026, 9, 1, 17));

      final restored = Task.fromJson(task.toJson());

      expect(restored, equals(task));
      expect(restored.priority, TaskPriority.high);
      expect(restored.dueDate, DateTime(2026, 9, 1, 17));
    });

    test('keeps sync metadata out of the Firestore payload', () {
      final json = buildTask().copyWith(isSynced: true).toFirestore();

      expect(json.containsKey('isSynced'), isFalse);
      expect(json.containsKey('isDeleted'), isFalse);
      expect(json['priority'], 'high');
      expect(json['createdAt'], isA<Timestamp>());
    });

    test('reads Firestore Timestamps and marks the row as synced', () {
      final task = Task.fromFirestore('remote-1', {
        'title': 'From server',
        'description': '',
        'priority': 'low',
        'dueDate': Timestamp.fromDate(DateTime(2026, 10, 5)),
        'isCompleted': true,
        'createdAt': Timestamp.fromDate(DateTime(2026, 8, 1)),
        'updatedAt': Timestamp.fromDate(DateTime(2026, 8, 2)),
      });

      expect(task.id, 'remote-1');
      expect(task.priority, TaskPriority.low);
      expect(task.dueDate, DateTime(2026, 10, 5));
      expect(task.isCompleted, isTrue);
      expect(task.isSynced, isTrue);
    });

    test('falls back to safe defaults for missing or unknown fields', () {
      final task = Task.fromJson({'id': 'partial'});

      expect(task.title, isEmpty);
      expect(task.priority, TaskPriority.medium);
      expect(task.dueDate, isNull);
      expect(task.isCompleted, isFalse);
    });
  });

  group('Task behaviour', () {
    test('copyWith can clear the due date', () {
      final task = buildTask(dueDate: DateTime(2026, 9, 1));

      expect(task.copyWith(clearDueDate: true).dueDate, isNull);
      expect(task.copyWith().dueDate, isNotNull);
    });

    test('is overdue only when pending and past due', () {
      final past = DateTime.now().subtract(const Duration(days: 2));
      final future = DateTime.now().add(const Duration(days: 2));

      expect(buildTask(dueDate: past).isOverdue, isTrue);
      expect(buildTask(dueDate: future).isOverdue, isFalse);
      expect(buildTask(dueDate: past, isCompleted: true).isOverdue, isFalse);
      expect(buildTask().isOverdue, isFalse);
    });
  });
}
