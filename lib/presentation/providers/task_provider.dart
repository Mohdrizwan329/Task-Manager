import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/errors/app_exception.dart';
import '../../data/models/task.dart';
import '../../data/models/task_priority.dart';
import '../../data/models/task_query.dart';
import '../../data/repositories/sync_result.dart';
import '../../data/repositories/task_repository.dart';
import '../../services/connectivity_service.dart';

/// Lifecycle of the task list itself.
enum LoadStatus { loading, ready, error }

/// What the sync indicator in the app bar should show.
enum SyncStatus {
  /// Everything on this device matches the server.
  synced,

  /// A sync pass is in flight.
  syncing,

  /// Local changes are queued because there is no connection.
  offline,

  /// Local changes are queued because the last sync failed.
  failed,

  /// No remote configured — the app is intentionally local-only.
  localOnly,
}

/// Owns all task-screen state and every piece of task business logic.
///
/// Widgets read from this and call its methods; they contain no data access,
/// filtering or sync rules of their own.
class TaskProvider extends ChangeNotifier {
  TaskProvider({
    required TaskRepository repository,
    required ConnectivityService connectivity,
  })  : _repository = repository,
        _connectivity = connectivity;

  final TaskRepository _repository;
  final ConnectivityService _connectivity;

  StreamSubscription<bool>? _connectivitySubscription;
  Timer? _searchDebounce;

  List<Task> _tasks = const [];
  TaskQuery _query = const TaskQuery();
  LoadStatus _status = LoadStatus.loading;
  AppException? _error;
  SyncStatus _syncStatus = SyncStatus.synced;
  String? _syncMessage;

  // ------------------------------------------------------------------ //
  // Exposed state
  // ------------------------------------------------------------------ //

  LoadStatus get status => _status;
  AppException? get error => _error;
  TaskQuery get query => _query;
  SyncStatus get syncStatus => _syncStatus;
  String? get syncMessage => _syncMessage;
  DateTime? get lastSyncAt => _repository.lastSyncAt;
  bool get isOnline => _connectivity.isOnline;
  int get pendingChangeCount => _repository.pendingChangeCount;

  /// Every live task, unfiltered — used for the counters.
  List<Task> get allTasks => _tasks;

  /// Tasks after search + filter + sort. This is what the list renders.
  List<Task> get visibleTasks => _query.apply(_tasks);

  int get completedCount => _tasks.where((task) => task.isCompleted).length;
  int get pendingCount => _tasks.length - completedCount;
  int get overdueCount => _tasks.where((task) => task.isOverdue).length;

  /// True when the underlying store is empty (as opposed to the filters simply
  /// matching nothing) — the two need different empty states.
  bool get hasNoTasksAtAll => _tasks.isEmpty;

  // ------------------------------------------------------------------ //
  // Lifecycle
  // ------------------------------------------------------------------ //

  Future<void> init() async {
    _syncStatus =
        _repository.hasRemote ? SyncStatus.synced : SyncStatus.localOnly;

    await _loadFromCache();

    _connectivitySubscription =
        _connectivity.onStatusChange.listen(_onConnectivityChanged);

    // Cached tasks are already on screen at this point; the first sync just
    // refreshes them in the background.
    unawaited(syncNow(silent: true));
  }

  Future<void> _loadFromCache() async {
    try {
      _tasks = _repository.getTasks();
      _status = LoadStatus.ready;
      _error = null;
    } on AppException catch (error) {
      _status = LoadStatus.error;
      _error = error;
    } catch (error) {
      _status = LoadStatus.error;
      _error = AppException.unknown(error);
    }
    _refreshSyncBadge();
    notifyListeners();
  }

  void _onConnectivityChanged(bool isOnline) {
    if (isOnline) {
      unawaited(syncNow(silent: true));
    } else {
      _syncStatus = SyncStatus.offline;
      _syncMessage = 'Offline — changes are saved on this device';
      notifyListeners();
    }
  }

  /// Pull-to-refresh / retry entry point.
  Future<void> refresh() async {
    await _loadFromCache();
    await syncNow();
  }

  // ------------------------------------------------------------------ //
  // Search, filter, sort — all local, no Firestore traffic
  // ------------------------------------------------------------------ //

  /// Debounced so typing does not rebuild the list on every keystroke.
  void search(String term) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 220), () {
      if (term == _query.search) return;
      _query = _query.copyWith(search: term);
      notifyListeners();
    });
  }

  void setFilter(TaskFilter filter) {
    if (filter == _query.filter) return;
    _query = _query.copyWith(filter: filter);
    notifyListeners();
  }

  void setSort(TaskSort sort) {
    if (sort == _query.sort) return;
    _query = _query.copyWith(sort: sort);
    notifyListeners();
  }

  void clearFilters() {
    _searchDebounce?.cancel();
    _query = const TaskQuery();
    notifyListeners();
  }

  // ------------------------------------------------------------------ //
  // Mutations
  // ------------------------------------------------------------------ //

  Future<Task> createTask({
    required String title,
    required String description,
    required TaskPriority priority,
    DateTime? dueDate,
  }) async {
    final task = await _repository.createTask(
      title: title,
      description: description,
      priority: priority,
      dueDate: dueDate,
    );
    await _reloadTasks();
    return task;
  }

  Future<Task> updateTask(Task task) async {
    final updated = await _repository.updateTask(task);
    await _reloadTasks();
    return updated;
  }

  Future<void> toggleCompletion(Task task) async {
    await _repository.setCompletion(task, isCompleted: !task.isCompleted);
    await _reloadTasks();
  }

  Future<void> deleteTask(Task task) async {
    await _repository.deleteTask(task);
    await _reloadTasks();
  }

  Future<void> restoreTask(Task task) async {
    await _repository.restoreTask(task);
    await _reloadTasks();
  }

  Task? taskById(String id) => _repository.getTask(id);

  Future<void> _reloadTasks() async {
    _tasks = _repository.getTasks();
    _status = LoadStatus.ready;
    _error = null;
    _refreshSyncBadge();
    notifyListeners();

    // A local write may have been pushed opportunistically; re-read shortly
    // after so the per-row "pending" dot clears without a manual refresh.
    unawaited(Future<void>.delayed(const Duration(milliseconds: 900), () {
      if (_isDisposed) return;
      _tasks = _repository.getTasks();
      _refreshSyncBadge();
      notifyListeners();
    }));
  }

  // ------------------------------------------------------------------ //
  // Sync
  // ------------------------------------------------------------------ //

  /// Runs a sync pass. [silent] suppresses the "syncing" spinner for passes
  /// the user did not explicitly ask for.
  Future<SyncResult> syncNow({bool silent = false}) async {
    if (!_repository.hasRemote) {
      _syncStatus = SyncStatus.localOnly;
      _syncMessage = 'Saved on this device only';
      notifyListeners();
      return SyncResult.skipped('Firebase is not configured');
    }

    if (!silent) {
      _syncStatus = SyncStatus.syncing;
      _syncMessage = 'Syncing…';
      notifyListeners();
    }

    final result = await _repository.sync();

    if (result.didRun) {
      if (result.isSuccess) {
        _tasks = _repository.getTasks();
        _error = null;
        if (_status == LoadStatus.error) _status = LoadStatus.ready;
      } else {
        _syncMessage = result.error?.message;
      }
    } else {
      _syncMessage = result.skippedReason;
    }

    _refreshSyncBadge(lastError: result.error);
    notifyListeners();
    return result;
  }

  /// Derives the app-bar badge from connectivity + pending-change count.
  void _refreshSyncBadge({AppException? lastError}) {
    if (!_repository.hasRemote) {
      _syncStatus = SyncStatus.localOnly;
      _syncMessage ??= 'Saved on this device only';
      return;
    }
    if (!_connectivity.isOnline) {
      _syncStatus = SyncStatus.offline;
      _syncMessage = 'Offline — changes are saved on this device';
      return;
    }
    if (lastError != null) {
      _syncStatus = SyncStatus.failed;
      _syncMessage = lastError.message;
      return;
    }
    if (_repository.pendingChangeCount > 0) {
      _syncStatus = SyncStatus.syncing;
      _syncMessage = '${_repository.pendingChangeCount} change(s) waiting';
      return;
    }
    _syncStatus = SyncStatus.synced;
    _syncMessage = null;
  }

  bool _isDisposed = false;

  @override
  void dispose() {
    _isDisposed = true;
    _searchDebounce?.cancel();
    _connectivitySubscription?.cancel();
    super.dispose();
  }
}
