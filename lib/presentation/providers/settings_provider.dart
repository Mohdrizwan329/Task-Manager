import 'package:flutter/material.dart';

import '../../data/local/local_task_data_source.dart';

/// Persists the user's light/dark preference in the local Hive meta box.
class SettingsProvider extends ChangeNotifier {
  SettingsProvider(this._local) {
    _themeMode = _readThemeMode();
  }

  final LocalTaskDataSource _local;

  ThemeMode _themeMode = ThemeMode.system;
  ThemeMode get themeMode => _themeMode;

  ThemeMode _readThemeMode() {
    final name = _local.themeModeName;
    return ThemeMode.values.firstWhere(
      (mode) => mode.name == name,
      orElse: () => ThemeMode.system,
    );
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (mode == _themeMode) return;
    _themeMode = mode;
    notifyListeners();
    await _local.setThemeModeName(mode.name);
  }

  /// Cycles system → light → dark → system for the app-bar toggle.
  Future<void> cycleThemeMode() {
    final next = switch (_themeMode) {
      ThemeMode.system => ThemeMode.light,
      ThemeMode.light => ThemeMode.dark,
      ThemeMode.dark => ThemeMode.system,
    };
    return setThemeMode(next);
  }
}
