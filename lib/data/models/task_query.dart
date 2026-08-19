import 'task.dart';

/// Completion filter applied to the visible list.
enum TaskFilter {
  all('All'),
  pending('Pending'),
  completed('Completed');

  const TaskFilter(this.label);
  final String label;
}

/// Ordering applied after filtering.
enum TaskSort {
  dueDate('Due date'),
  priority('Priority'),
  createdDate('Created');

  const TaskSort(this.label);
  final String label;
}

/// An immutable description of "which tasks the user wants to see".
///
/// Pure value object — no I/O — so search/filter/sort run entirely in memory
/// over the locally cached list and never trigger a Firestore read.
class TaskQuery {
  const TaskQuery({
    this.search = '',
    this.filter = TaskFilter.all,
    this.sort = TaskSort.dueDate,
  });

  final String search;
  final TaskFilter filter;
  final TaskSort sort;

  bool get isActive =>
      search.trim().isNotEmpty ||
      filter != TaskFilter.all ||
      sort != TaskSort.dueDate;

  TaskQuery copyWith({String? search, TaskFilter? filter, TaskSort? sort}) =>
      TaskQuery(
        search: search ?? this.search,
        filter: filter ?? this.filter,
        sort: sort ?? this.sort,
      );

  /// Applies search → filter → sort to [tasks] and returns a new list.
  ///
  /// Tombstoned tasks (pending remote deletion) are always excluded.
  List<Task> apply(List<Task> tasks) {
    final term = search.trim().toLowerCase();

    final result = tasks.where((task) {
      if (task.isDeleted) return false;

      if (term.isNotEmpty && !task.title.toLowerCase().contains(term)) {
        return false;
      }

      return switch (filter) {
        TaskFilter.all => true,
        TaskFilter.pending => !task.isCompleted,
        TaskFilter.completed => task.isCompleted,
      };
    }).toList();

    result.sort(_comparator);
    return result;
  }

  int _comparator(Task a, Task b) {
    // Completed tasks always sink to the bottom of a mixed list.
    if (a.isCompleted != b.isCompleted) return a.isCompleted ? 1 : -1;

    switch (sort) {
      case TaskSort.dueDate:
        final result = _compareDueDate(a, b);
        if (result != 0) return result;
        return b.priority.weight.compareTo(a.priority.weight);
      case TaskSort.priority:
        final result = b.priority.weight.compareTo(a.priority.weight);
        if (result != 0) return result;
        return _compareDueDate(a, b);
      case TaskSort.createdDate:
        return b.createdAt.compareTo(a.createdAt);
    }
  }

  /// Earliest due date first; tasks without a due date go last.
  static int _compareDueDate(Task a, Task b) {
    final aDate = a.dueDate;
    final bDate = b.dueDate;
    if (aDate == null && bDate == null) return 0;
    if (aDate == null) return 1;
    if (bDate == null) return -1;
    return aDate.compareTo(bDate);
  }
}
