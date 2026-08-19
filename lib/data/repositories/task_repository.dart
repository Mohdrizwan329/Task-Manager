import 'dart:async';

import 'package:uuid/uuid.dart';

import '../../core/errors/app_exception.dart';
import '../../services/connectivity_service.dart';
import '../local/local_task_data_source.dart';
import '../models/task.dart';
import '../models/task_priority.dart';
import '../remote/firestore_task_data_source.dart';
import 'sync_result.dart';

/// Offline-first task repository.
///
/// Contract with the rest of the app:
///  * **Reads always come from local storage.** They never fail because of the
///    network and never cost a Firestore read, which is what makes search and
///    filtering free.
///  * **Writes always land locally first**, flagged `isSynced: false`. The
///    caller's future completes as soon as the local write is durable, so the
///    UI stays responsive regardless of connectivity.
///  * **Firestore is reconciled afterwards**, either opportunistically right
///    after the write or during the next [sync] pass.
///
/// Conflicts are resolved last-write-wins on `updatedAt`, with local pending
/// changes always taking precedence until they have been pushed.
class TaskRepository {
  TaskRepository({
    required LocalTaskDataSource local,
    required ConnectivityService connectivity,
    FirestoreTaskDataSource? remote,
    Uuid? uuid,
  })  : _local = local,
        _connectivity = connectivity,
        _remote = remote,
        _uuid = uuid ?? const Uuid();

  final LocalTaskDataSource _local;
  final ConnectivityService _connectivity;
  final FirestoreTaskDataSource? _remote;
  final Uuid _uuid;

  bool _isSyncing = false;

  /// Whether a remote backend is wired up at all.
  bool get hasRemote => _remote != null;

  bool get isOnline => _connectivity.isOnline;

  DateTime? get lastSyncAt => _local.lastSyncAt;

  int get pendingChangeCount => _local.readPending().length;

  // ------------------------------------------------------------------ //
  // Reads
  // ------------------------------------------------------------------ //

  /// All live tasks (tombstones excluded), newest local state.
  List<Task> getTasks() =>
      _local.readAll().where((task) => !task.isDeleted).toList(growable: false);

  Task? getTask(String id) {
    final task = _local.read(id);
    return (task == null || task.isDeleted) ? null : task;
  }

  // ------------------------------------------------------------------ //
  // Writes — local first, remote best-effort
  // ------------------------------------------------------------------ //

  Future<Task> createTask({
    required String title,
    required String description,
    required TaskPriority priority,
    DateTime? dueDate,
  }) async {
    final now = DateTime.now();
    final task = Task(
      id: _uuid.v4(),
      title: title.trim(),
      description: description.trim(),
      priority: priority,
      dueDate: dueDate,
      isCompleted: false,
      createdAt: now,
      updatedAt: now,
      isSynced: false,
    );

    await _local.save(task);
    unawaited(_pushSilently(task));
    return task;
  }

  Future<Task> updateTask(Task task) async {
    final updated = task.copyWith(
      updatedAt: DateTime.now(),
      isSynced: false,
    );
    await _local.save(updated);
    unawaited(_pushSilently(updated));
    return updated;
  }

  Future<Task> setCompletion(Task task, {required bool isCompleted}) {
    return updateTask(task.copyWith(isCompleted: isCompleted));
  }

  /// Soft-deletes locally so the deletion itself can be synced later, then
  /// tries to remove it remotely straight away.
  Future<void> deleteTask(Task task) async {
    final tombstone = task.copyWith(
      isDeleted: true,
      isSynced: false,
      updatedAt: DateTime.now(),
    );
    await _local.save(tombstone);
    unawaited(_pushSilently(tombstone));
  }

  /// Restores a soft-deleted task (used by the "Undo" snackbar action).
  Future<void> restoreTask(Task task) async {
    final restored = task.copyWith(
      isDeleted: false,
      isSynced: false,
      updatedAt: DateTime.now(),
    );
    await _local.save(restored);
    unawaited(_pushSilently(restored));
  }

  /// Best-effort single-row push. Failures are swallowed on purpose — the row
  /// stays flagged as pending and the next [sync] retries it.
  Future<void> _pushSilently(Task task) async {
    final remote = _remote;
    if (remote == null || !_connectivity.isOnline) return;
    try {
      if (task.isDeleted) {
        await remote.delete(task.id);
        await _local.remove(task.id);
      } else {
        await remote.upsert(task);
        // Re-read first: the user may have edited the task again while the
        // network call was in flight, and that newer edit must stay pending.
        final current = _local.read(task.id);
        if (current != null && current.updatedAt == task.updatedAt) {
          await _local.save(current.copyWith(isSynced: true));
        }
      }
    } on AppException {
      // Left pending for the next sync pass.
    }
  }

  // ------------------------------------------------------------------ //
  // Synchronisation
  // ------------------------------------------------------------------ //

  /// Pushes pending local changes, then pulls the remote state and merges it.
  ///
  /// Safe to call often: it is a no-op while another pass is running, while
  /// offline, or when no remote is configured.
  Future<SyncResult> sync() async {
    final remote = _remote;
    if (remote == null) {
      return SyncResult.skipped('Firebase is not configured');
    }
    if (_isSyncing) {
      return SyncResult.skipped('A sync is already running');
    }
    if (!await _connectivity.refresh()) {
      return SyncResult.skipped('You are offline');
    }

    _isSyncing = true;
    try {
      final pushStats = await _push(remote);
      final pullStats = await _pull(remote);
      await _local.setLastSyncAt(DateTime.now());

      return SyncResult(
        pushed: pushStats.$1,
        pulled: pullStats.$1,
        deleted: pushStats.$2 + pullStats.$2,
      );
    } on AppException catch (error) {
      return SyncResult.failed(error);
    } catch (error) {
      return SyncResult.failed(AppException.unknown(error));
    } finally {
      _isSyncing = false;
    }
  }

  /// Sends every pending local change upstream.
  /// Returns (upserted, deleted).
  Future<(int, int)> _push(FirestoreTaskDataSource remote) async {
    final pending = _local.readPending();
    if (pending.isEmpty) return (0, 0);

    final tombstones = pending.where((task) => task.isDeleted).toList();
    final upserts = pending.where((task) => !task.isDeleted).toList();

    if (upserts.isNotEmpty) {
      await remote.upsertBatch(upserts);
      // Only mark rows the user has not touched again since the batch started.
      final confirmed = <Task>[];
      for (final task in upserts) {
        final current = _local.read(task.id);
        if (current != null && current.updatedAt == task.updatedAt) {
          confirmed.add(current.copyWith(isSynced: true));
        }
      }
      await _local.saveAll(confirmed);
    }

    for (final tombstone in tombstones) {
      await remote.delete(tombstone.id);
      await _local.remove(tombstone.id);
    }

    return (upserts.length, tombstones.length);
  }

  /// Merges the remote collection into local storage.
  /// Returns (pulled, deletedLocally).
  Future<(int, int)> _pull(FirestoreTaskDataSource remote) async {
    final remoteTasks = await remote.fetchAll();
    final remoteById = {for (final task in remoteTasks) task.id: task};
    final localById = {for (final task in _local.readAll()) task.id: task};

    final toSave = <Task>[];
    for (final remoteTask in remoteTasks) {
      final localTask = localById[remoteTask.id];

      if (localTask == null) {
        toSave.add(remoteTask); // Created on another device.
        continue;
      }
      if (!localTask.isSynced) {
        continue; // Unpushed local edit wins; it will go up next pass.
      }
      if (remoteTask.updatedAt.isAfter(localTask.updatedAt)) {
        toSave.add(remoteTask); // Newer elsewhere.
      }
    }

    // A row that is fully synced yet absent remotely was deleted on another
    // device. Rows still pending are *not* touched — they may be new creates
    // that simply have not been uploaded yet.
    final staleIds = localById.values
        .where((task) => task.isSynced && !remoteById.containsKey(task.id))
        .map((task) => task.id)
        .toList();

    if (toSave.isNotEmpty) await _local.saveAll(toSave);
    if (staleIds.isNotEmpty) await _local.removeAll(staleIds);

    return (toSave.length, staleIds.length);
  }
}
