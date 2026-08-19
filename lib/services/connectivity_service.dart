import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';

/// Thin wrapper over `connectivity_plus` that reduces the platform's list of
/// active interfaces down to a single "are we online?" boolean stream.
///
/// Note: this reports *reachability of a network*, not of Firestore. The
/// repository still has to handle a write failing on a connected-but-captive
/// network, which is why every remote call is guarded independently.
class ConnectivityService {
  ConnectivityService({Connectivity? connectivity})
      : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  final StreamController<bool> _controller = StreamController<bool>.broadcast();
  StreamSubscription<List<ConnectivityResult>>? _subscription;

  bool _isOnline = true;
  bool get isOnline => _isOnline;

  /// Emits only when the online/offline state actually flips.
  Stream<bool> get onStatusChange => _controller.stream;

  Future<void> init() async {
    _isOnline = _resolve(await _safeCheck());
    _subscription = _connectivity.onConnectivityChanged.listen(
      (results) {
        final next = _resolve(results);
        if (next == _isOnline) return;
        _isOnline = next;
        _controller.add(next);
      },
      onError: (_) {
        // Treat an unreadable platform channel as "assume online" so the app
        // still attempts syncs rather than silently staying local forever.
        if (!_isOnline) {
          _isOnline = true;
          _controller.add(true);
        }
      },
    );
  }

  Future<bool> refresh() async {
    final next = _resolve(await _safeCheck());
    if (next != _isOnline) {
      _isOnline = next;
      _controller.add(next);
    }
    return _isOnline;
  }

  Future<List<ConnectivityResult>> _safeCheck() async {
    try {
      return await _connectivity.checkConnectivity();
    } catch (_) {
      return const [ConnectivityResult.wifi];
    }
  }

  static bool _resolve(List<ConnectivityResult> results) =>
      results.isNotEmpty &&
      !results.every((result) => result == ConnectivityResult.none);

  Future<void> dispose() async {
    await _subscription?.cancel();
    await _controller.close();
  }
}
