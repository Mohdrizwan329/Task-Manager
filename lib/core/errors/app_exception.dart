/// Domain-level failure surfaced to the presentation layer.
///
/// Data sources translate their platform-specific errors (FirebaseException,
/// SocketException, Hive errors, ...) into this type so the UI never has to
/// reason about infrastructure details.
class AppException implements Exception {
  const AppException(this.message, {this.code, this.isRecoverable = true});

  /// Human readable, safe to display directly in the UI.
  final String message;

  /// Original error code, when the source provided one.
  final String? code;

  /// Whether retrying the same operation could reasonably succeed.
  final bool isRecoverable;

  factory AppException.network() => const AppException(
        'No internet connection. Your changes are saved on this device and '
        'will sync automatically.',
        code: 'unavailable',
      );

  factory AppException.unknown([Object? error]) => AppException(
        'Something went wrong. Please try again.${error == null ? '' : ''}',
        code: 'unknown',
      );

  @override
  String toString() => 'AppException(${code ?? '-'}): $message';
}
