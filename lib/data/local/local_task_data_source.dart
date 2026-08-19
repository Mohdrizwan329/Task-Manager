import 'dart:convert';

import 'package:hive_ce_flutter/hive_flutter.dart';

import '../../core/errors/app_exception.dart';
import '../models/task.dart';

/// Hive-backed persistent cache. This is the app's source of truth: every read
/// the UI performs comes from here, so the app works identically offline.
///
/// Tasks are stored as JSON strings keyed by task id, which keeps the box
/// schema-free — no generated type adapters to keep in sync with the model.
class LocalTaskDataSource {
  static const String tasksBoxName = 'tasks';
  static const String metaBoxName = 'task_meta';

  static const String _lastSyncKey = 'lastSyncAt';
  static const String _themeModeKey = 'themeMode';

  late final Box<String> _tasks;
  late final Box<String> _meta;

  bool _isOpen = false;

  /// Opens the Hive boxes. Must be awaited before any other member is used.
  ///
  /// [directory] is only meant for tests, which need a disposable location and
  /// cannot rely on `path_provider`'s platform channel.
  Future<void> init({String? directory}) async {
    if (_isOpen) return;
    if (directory == null) {
      await Hive.initFlutter();
    } else {
      Hive.init(directory);
    }
    _tasks = await Hive.openBox<String>(tasksBoxName);
    _meta = await Hive.openBox<String>(metaBoxName);
    _isOpen = true;
  }

  /// Every stored row, including tombstones — the sync engine needs those.
  List<Task> readAll() {
    try {
      return _tasks.values
          .map((raw) => Task.fromJson(
              jsonDecode(raw) as Map<String, dynamic>))
          .toList(growable: false);
    } catch (error) {
      throw const AppException('Could not read tasks stored on this device.',
          code: 'local-read-failed');
    }
  }

  /// Rows with local changes Firestore has not accepted yet.
  List<Task> readPending() =>
      readAll().where((task) => !task.isSynced).toList(growable: false);

  Task? read(String id) {
    final raw = _tasks.get(id);
    if (raw == null) return null;
    return Task.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> save(Task task) => _tasks.put(task.id, _encode(task));

  Future<void> saveAll(Iterable<Task> tasks) => _tasks.putAll(
        {for (final task in tasks) task.id: _encode(task)},
      );

  /// Hard delete — used once a remote delete is confirmed.
  Future<void> remove(String id) => _tasks.delete(id);

  Future<void> removeAll(Iterable<String> ids) => _tasks.deleteAll(ids);

  Future<void> clear() => _tasks.clear();

  DateTime? get lastSyncAt {
    final raw = _meta.get(_lastSyncKey);
    return raw == null ? null : DateTime.tryParse(raw);
  }

  Future<void> setLastSyncAt(DateTime time) =>
      _meta.put(_lastSyncKey, time.toIso8601String());

  String? get themeModeName => _meta.get(_themeModeKey);

  Future<void> setThemeModeName(String name) => _meta.put(_themeModeKey, name);

  String _encode(Task task) => jsonEncode(task.toJson());
}
