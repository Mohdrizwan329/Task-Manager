import 'package:flutter_test/flutter_test.dart';
import 'package:taskmanager/data/models/task.dart';
import 'package:taskmanager/data/models/task_priority.dart';
import 'package:taskmanager/data/models/task_query.dart';

Task task(
  String id,
  String title, {
  TaskPriority priority = TaskPriority.medium,
  DateTime? dueDate,
  bool isCompleted = false,
  bool isDeleted = false,
  DateTime? createdAt,
}) {
  final created = createdAt ?? DateTime(2026, 1, 1);
  return Task(
    id: id,
    title: title,
    description: '',
    priority: priority,
    dueDate: dueDate,
    isCompleted: isCompleted,
    createdAt: created,
    updatedAt: created,
    isDeleted: isDeleted,
  );
}

void main() {
  final tasks = [
    task('1', 'Buy groceries',
        priority: TaskPriority.low, dueDate: DateTime(2026, 9, 10)),
    task('2', 'Write REPORT',
        priority: TaskPriority.high, dueDate: DateTime(2026, 9, 3)),
    task('3', 'Call the bank', priority: TaskPriority.medium),
    task('4', 'Archive report', isCompleted: true, priority: TaskPriority.high),
    task('5', 'Deleted task', isDeleted: true),
  ];

  group('search', () {
    test('matches titles case-insensitively', () {
      final result = const TaskQuery(search: 'report').apply(tasks);

      expect(result.map((t) => t.id), containsAll(['2', '4']));
      expect(result.length, 2);
    });

    test('ignores surrounding whitespace and matches nothing gracefully', () {
      expect(const TaskQuery(search: '   ').apply(tasks).length, 4);
      expect(const TaskQuery(search: 'zzz').apply(tasks), isEmpty);
    });
  });

  group('filter', () {
    test('splits pending and completed', () {
      expect(
        const TaskQuery(filter: TaskFilter.pending).apply(tasks).map((t) => t.id),
        ['2', '1', '3'],
      );
      expect(
        const TaskQuery(filter: TaskFilter.completed)
            .apply(tasks)
            .map((t) => t.id),
        ['4'],
      );
    });

    test('always hides tombstoned tasks', () {
      final ids = const TaskQuery().apply(tasks).map((t) => t.id);
      expect(ids, isNot(contains('5')));
    });
  });

  group('sort', () {
    test('by due date puts the soonest first and undated last', () {
      final result = const TaskQuery(sort: TaskSort.dueDate).apply(tasks);

      expect(result.map((t) => t.id), ['2', '1', '3', '4']);
    });

    test('by priority ranks high above low', () {
      final result = const TaskQuery(sort: TaskSort.priority).apply(tasks);

      expect(result.first.priority, TaskPriority.high);
      expect(result.map((t) => t.id).take(3), ['2', '3', '1']);
    });

    test('by creation date is newest first', () {
      final list = [
        task('old', 'Old', createdAt: DateTime(2026, 1, 1)),
        task('new', 'New', createdAt: DateTime(2026, 6, 1)),
      ];

      final result = const TaskQuery(sort: TaskSort.createdDate).apply(list);

      expect(result.map((t) => t.id), ['new', 'old']);
    });

    test('completed tasks always sink to the bottom', () {
      final result = const TaskQuery(sort: TaskSort.priority).apply(tasks);

      expect(result.last.id, '4');
    });
  });

  test('apply does not mutate the source list', () {
    final source = List<Task>.from(tasks);
    const TaskQuery(sort: TaskSort.priority).apply(source);

    expect(source.map((t) => t.id), ['1', '2', '3', '4', '5']);
  });
}
