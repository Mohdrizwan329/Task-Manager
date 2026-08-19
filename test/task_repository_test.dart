import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:taskmanager/data/local/local_task_data_source.dart';
import 'package:taskmanager/data/models/task_priority.dart';
import 'package:taskmanager/data/repositories/task_repository.dart';
import 'package:taskmanager/services/connectivity_service.dart';

/// Exercises the offline path: no remote is wired up, so every write must
/// still land locally and survive a restart.
void main() {
  late Directory directory;
  late LocalTaskDataSource local;
  late TaskRepository repository;

  Future<void> openStore() async {
    local = LocalTaskDataSource();
    await local.init(directory: directory.path);
    repository = TaskRepository(
      local: local,
      connectivity: ConnectivityService(),
    );
  }

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('taskmanager_test');
    await openStore();
  });

  tearDown(() async {
    await Hive.close();
    if (directory.existsSync()) directory.deleteSync(recursive: true);
  });

  test('a created task is readable immediately and flagged as pending', () async {
    final task = await repository.createTask(
      title: '  Ship the build  ',
      description: ' with release notes ',
      priority: TaskPriority.high,
      dueDate: DateTime(2026, 9, 20),
    );

    expect(task.title, 'Ship the build');
    expect(task.description, 'with release notes');
    expect(task.isSynced, isFalse);
    expect(repository.getTasks().single.id, task.id);
    expect(repository.pendingChangeCount, 1);
  });

  test('tasks survive a restart of the app', () async {
    await repository.createTask(
      title: 'Persisted task',
      description: '',
      priority: TaskPriority.low,
    );

    // Simulate a cold start: close every box and reopen the same directory.
    await Hive.close();
    await openStore();

    expect(repository.getTasks().single.title, 'Persisted task');
  });

  test('updating a task bumps updatedAt and re-queues it for sync', () async {
    final created = await repository.createTask(
      title: 'Draft',
      description: '',
      priority: TaskPriority.medium,
    );

    final updated = await repository.updateTask(
      created.copyWith(title: 'Final', isSynced: true),
    );

    expect(updated.title, 'Final');
    expect(updated.isSynced, isFalse);
    expect(
      updated.updatedAt.isAfter(created.updatedAt) ||
          updated.updatedAt == created.updatedAt,
      isTrue,
    );
    expect(repository.getTasks().single.title, 'Final');
  });

  test('completion toggles both ways', () async {
    final task = await repository.createTask(
      title: 'Toggle me',
      description: '',
      priority: TaskPriority.medium,
    );

    final done = await repository.setCompletion(task, isCompleted: true);
    expect(done.isCompleted, isTrue);

    final undone = await repository.setCompletion(done, isCompleted: false);
    expect(undone.isCompleted, isFalse);
  });

  test('delete tombstones the row so the deletion can sync later', () async {
    final task = await repository.createTask(
      title: 'Remove me',
      description: '',
      priority: TaskPriority.medium,
    );

    await repository.deleteTask(task);

    expect(repository.getTasks(), isEmpty);
    expect(repository.getTask(task.id), isNull);
    // The tombstone itself is still stored, waiting to be pushed.
    expect(local.readPending().single.isDeleted, isTrue);
  });

  test('restore brings a deleted task back', () async {
    final task = await repository.createTask(
      title: 'Undo me',
      description: '',
      priority: TaskPriority.medium,
    );

    await repository.deleteTask(task);
    await repository.restoreTask(task);

    expect(repository.getTasks().single.id, task.id);
  });

  test('sync is skipped cleanly when no remote is configured', () async {
    expect(repository.hasRemote, isFalse);

    final result = await repository.sync();

    expect(result.didRun, isFalse);
    expect(result.skippedReason, contains('Firebase'));
  });
}
