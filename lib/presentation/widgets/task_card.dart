import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatting.dart';
import '../../data/models/task.dart';
import 'priority_badge.dart';

/// One row in the task list.
///
/// Purely presentational: it reports intent through callbacks and never talks
/// to the repository or provider itself.
class TaskCard extends StatelessWidget {
  const TaskCard({
    super.key,
    required this.task,
    required this.onTap,
    required this.onToggleCompleted,
    required this.onEdit,
    required this.onDelete,
  });

  final Task task;
  final VoidCallback onTap;
  final VoidCallback onToggleCompleted;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final done = task.isCompleted;

    return Dismissible(
      key: ValueKey('dismiss-${task.id}'),
      direction: DismissDirection.endToStart,
      background: _deleteBackground(scheme),
      confirmDismiss: (_) async {
        onDelete();
        // The provider removes the row itself and offers an undo, so the
        // Dismissible must not also remove it from the tree.
        return false;
      },
      child: Card(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 12, 12, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _CompletionCheckbox(
                  isCompleted: done,
                  onChanged: onToggleCompleted,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              task.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium?.copyWith(
                                decoration:
                                    done ? TextDecoration.lineThrough : null,
                                decorationColor: scheme.outline,
                                color: done ? scheme.outline : scheme.onSurface,
                              ),
                            ),
                          ),
                          if (!task.isSynced)
                            Padding(
                              padding: const EdgeInsets.only(left: 8, top: 5),
                              child: _PendingDot(color: scheme.tertiary),
                            ),
                        ],
                      ),
                      if (task.description.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          task.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            height: 1.35,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          PriorityBadge(
                            priority: task.priority,
                            dense: true,
                            muted: done,
                          ),
                          if (task.dueDate != null) ...[
                            const SizedBox(width: 8),
                            Flexible(child: _DueChip(task: task)),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                _OverflowMenu(onEdit: onEdit, onDelete: onDelete),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _deleteBackground(ColorScheme scheme) => Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        decoration: BoxDecoration(
          color: scheme.errorContainer,
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        ),
        child: Icon(Icons.delete_outline, color: scheme.onErrorContainer),
      );
}

class _CompletionCheckbox extends StatelessWidget {
  const _CompletionCheckbox({required this.isCompleted, required this.onChanged});

  final bool isCompleted;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Semantics(
      checked: isCompleted,
      label: isCompleted ? 'Mark as pending' : 'Mark as completed',
      child: IconButton(
        onPressed: onChanged,
        visualDensity: VisualDensity.compact,
        icon: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isCompleted ? scheme.primary : Colors.transparent,
            border: Border.all(
              color: isCompleted ? scheme.primary : scheme.outline,
              width: 1.8,
            ),
          ),
          child: isCompleted
              ? Icon(Icons.check, size: 15, color: scheme.onPrimary)
              : null,
        ),
      ),
    );
  }
}

/// Amber dot meaning "saved here, not on the server yet".
class _PendingDot extends StatelessWidget {
  const _PendingDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Waiting to sync',
      child: Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
    );
  }
}

class _DueChip extends StatelessWidget {
  const _DueChip({required this.task});

  final Task task;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final overdue = task.isOverdue;
    final color = overdue
        ? scheme.error
        : task.isCompleted
            ? scheme.outline
            : scheme.onSurfaceVariant;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          overdue ? Icons.error_outline : Icons.event_outlined,
          size: 14,
          color: color,
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            DateFormatting.relativeDueDate(task.dueDate!),
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              color: color,
              fontWeight: overdue ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

class _OverflowMenu extends StatelessWidget {
  const _OverflowMenu({required this.onEdit, required this.onDelete});

  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      icon: Icon(
        Icons.more_horiz,
        size: 20,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      tooltip: 'Task actions',
      onSelected: (value) => value == 'edit' ? onEdit() : onDelete(),
      itemBuilder: (context) => const [
        PopupMenuItem(
          value: 'edit',
          child: ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.edit_outlined, size: 20),
            title: Text('Edit'),
          ),
        ),
        PopupMenuItem(
          value: 'delete',
          child: ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.delete_outline, size: 20),
            title: Text('Delete'),
          ),
        ),
      ],
    );
  }
}
