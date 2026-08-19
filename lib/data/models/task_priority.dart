import 'package:flutter/material.dart';

/// Importance of a task. The stored value is the [name] string so the
/// serialized form stays readable in Firestore and stable across releases.
enum TaskPriority {
  low(label: 'Low', weight: 0, color: Color(0xFF2E9E6B)),
  medium(label: 'Medium', weight: 1, color: Color(0xFFD98324)),
  high(label: 'High', weight: 2, color: Color(0xFFD64545));

  const TaskPriority({
    required this.label,
    required this.weight,
    required this.color,
  });

  final String label;

  /// Higher means more urgent — used when sorting.
  final int weight;

  final Color color;

  static TaskPriority fromName(String? value) {
    return TaskPriority.values.firstWhere(
      (priority) => priority.name == value,
      orElse: () => TaskPriority.medium,
    );
  }
}
