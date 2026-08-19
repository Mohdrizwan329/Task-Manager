import '../../core/errors/app_exception.dart';

/// Outcome of one synchronisation pass.
class SyncResult {
  const SyncResult({
    this.pushed = 0,
    this.pulled = 0,
    this.deleted = 0,
    this.error,
    this.skippedReason,
  });

  /// Local changes accepted by Firestore.
  final int pushed;

  /// Remote changes written into local storage.
  final int pulled;

  /// Tombstones removed remotely, plus rows deleted on another device.
  final int deleted;

  final AppException? error;

  /// Set when the sync never ran (offline, Firebase not configured, ...).
  final String? skippedReason;

  bool get didRun => skippedReason == null;
  bool get isSuccess => error == null && didRun;
  bool get changedAnything => pushed > 0 || pulled > 0 || deleted > 0;

  factory SyncResult.skipped(String reason) =>
      SyncResult(skippedReason: reason);

  factory SyncResult.failed(AppException error) => SyncResult(error: error);
}
