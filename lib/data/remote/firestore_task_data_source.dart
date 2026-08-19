import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/errors/app_exception.dart';
import '../models/task.dart';

/// Cloud Firestore remote data source.
///
/// Firestore's own offline cache is disabled (see [FirestoreTaskDataSource.create])
/// because this app implements its own offline layer; leaving both on would
/// produce two competing sources of truth.
class FirestoreTaskDataSource {
  FirestoreTaskDataSource(this._firestore);

  final FirebaseFirestore _firestore;

  static const String collectionPath = 'tasks';

  /// Timeout applied to every call so a half-open socket cannot hang the UI.
  static const Duration _timeout = Duration(seconds: 12);

  CollectionReference<Map<String, dynamic>> get _collection =>
      _firestore.collection(collectionPath);

  Future<List<Task>> fetchAll() {
    return _guard(() async {
      final snapshot = await _collection.get().timeout(_timeout);
      return snapshot.docs
          .map((doc) => Task.fromFirestore(doc.id, doc.data()))
          .toList(growable: false);
    });
  }

  Future<Task?> fetchOne(String id) {
    return _guard(() async {
      final doc = await _collection.doc(id).get().timeout(_timeout);
      final data = doc.data();
      if (!doc.exists || data == null) return null;
      return Task.fromFirestore(doc.id, data);
    });
  }

  /// Create-or-replace. Using the local id as the document id makes the write
  /// idempotent, so a retried sync can never duplicate a task.
  Future<void> upsert(Task task) {
    return _guard(() async {
      await _collection
          .doc(task.id)
          .set(task.toFirestore(), SetOptions(merge: true))
          .timeout(_timeout);
    });
  }

  Future<void> delete(String id) {
    return _guard(() async {
      await _collection.doc(id).delete().timeout(_timeout);
    });
  }

  /// Writes many tasks in one atomic batch (used by the push phase of a sync).
  Future<void> upsertBatch(List<Task> tasks) {
    if (tasks.isEmpty) return Future.value();
    return _guard(() async {
      final batch = _firestore.batch();
      for (final task in tasks) {
        batch.set(
          _collection.doc(task.id),
          task.toFirestore(),
          SetOptions(merge: true),
        );
      }
      await batch.commit().timeout(_timeout);
    });
  }

  /// Translates infrastructure errors into [AppException]s.
  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on FirebaseException catch (error) {
      throw AppException(
        _messageForCode(error.code, error.message),
        code: error.code,
        isRecoverable: error.code != 'permission-denied',
      );
    } on TimeoutException {
      throw const AppException(
        'The server took too long to respond. Working offline for now.',
        code: 'timeout',
      );
    } on SocketException {
      throw AppException.network();
    } catch (error) {
      throw AppException.unknown(error);
    }
  }

  static String _messageForCode(String code, String? fallback) {
    return switch (code) {
      'unavailable' || 'network-request-failed' =>
        'Cannot reach Firestore right now. Your changes stay on this device '
            'and will sync when you are back online.',
      'permission-denied' =>
        'This device is not allowed to read or write tasks. Check your '
            'Firestore security rules.',
      'not-found' => 'That task no longer exists on the server.',
      'deadline-exceeded' => 'The request timed out. Please try again.',
      'unauthenticated' => 'You need to sign in before syncing tasks.',
      _ => fallback ?? 'Firestore error ($code).',
    };
  }
}
