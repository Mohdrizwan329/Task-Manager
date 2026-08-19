import 'package:cloud_firestore/cloud_firestore.dart';

import 'data/local/local_task_data_source.dart';
import 'data/remote/firestore_task_data_source.dart';
import 'data/repositories/task_repository.dart';
import 'services/connectivity_service.dart';
import 'services/firebase_bootstrap.dart';

/// Everything the widget tree needs, built once at startup.
///
/// Keeping the graph in one place means the UI never constructs a data source
/// of its own, and the splash screen has a single future to wait on.
class AppDependencies {
  const AppDependencies({
    required this.local,
    required this.connectivity,
    required this.repository,
  });

  final LocalTaskDataSource local;
  final ConnectivityService connectivity;
  final TaskRepository repository;

  /// Opens local storage, brings up Firebase (if it is configured) and starts
  /// listening for connectivity changes.
  ///
  /// Throws only if *local* storage cannot be opened — that is the one failure
  /// the app cannot render around, since local storage is its source of truth.
  /// A missing or unreachable Firebase is absorbed and simply leaves the app
  /// in local-only mode.
  static Future<AppDependencies> create() async {
    final local = LocalTaskDataSource();
    await local.init();

    await FirebaseBootstrap.ensureInitialized();

    final connectivity = ConnectivityService();
    await connectivity.init();

    return AppDependencies(
      local: local,
      connectivity: connectivity,
      repository: TaskRepository(
        local: local,
        connectivity: connectivity,
        remote: FirebaseBootstrap.isReady
            ? FirestoreTaskDataSource(FirebaseFirestore.instance)
            : null,
      ),
    );
  }
}
