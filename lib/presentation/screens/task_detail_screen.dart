import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatting.dart';
import '../../data/models/task.dart';
import '../providers/task_provider.dart';
import '../widgets/priority_badge.dart';
import '../widgets/state_views.dart';
import 'task_form_screen.dart';

/// Read-only view of a single task.
///
/// Looks the task up by id on every build so edits made here (or by a sync
/// arriving in the background) are reflected immediately.
class TaskDetailScreen extends StatelessWidget {
  const TaskDetailScreen({super.key, required this.taskId});

  final String taskId;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TaskProvider>();
    final task = provider.taskById(taskId);

    if (task == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Task')),
        body: StateMessage(
          icon: Icons.search_off,
          title: 'Task not found',
          message: 'This task was deleted, either here or on another device.',
          actionLabel: 'Back to list',
          onAction: () => Navigator.of(context).pop(),
        ),
      );
    }

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Task details'),
        actions: [
          IconButton(
            tooltip: 'Edit',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => TaskFormScreen(task: task),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Delete',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _confirmDelete(context, provider, task),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
            AppTheme.gutter, 8, AppTheme.gutter, 110),
        children: [
          Row(
            children: [
              _StatusPill(isCompleted: task.isCompleted),
              const SizedBox(width: 8),
              PriorityBadge(priority: task.priority),
              if (!task.isSynced) ...[
                const SizedBox(width: 8),
                _MetaPill(
                  icon: Icons.cloud_upload_outlined,
                  label: 'Waiting to sync',
                  color: scheme.tertiary,
                ),
              ],
            ],
          ),
          const SizedBox(height: 20),
          Text(
            task.title,
            style: theme.textTheme.headlineSmall?.copyWith(
              decoration:
                  task.isCompleted ? TextDecoration.lineThrough : null,
              decorationColor: scheme.outline,
            ),
          ),
          const SizedBox(height: 22),
          _Section(
            title: 'Description',
            child: Text(
              task.description.isEmpty
                  ? 'No description was added for this task.'
                  : task.description,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: task.description.isEmpty
                    ? scheme.onSurfaceVariant
                    : scheme.onSurface,
                fontStyle:
                    task.description.isEmpty ? FontStyle.italic : null,
              ),
            ),
          ),
          const SizedBox(height: 14),
          _Section(
            title: 'Schedule',
            child: Column(
              children: [
                _DetailRow(
                  icon: Icons.event_outlined,
                  label: 'Due date',
                  value: task.dueDate == null
                      ? 'Not set'
                      : DateFormatting.withTime(task.dueDate!),
                  hint: task.dueDate == null
                      ? null
                      : DateFormatting.relativeDueDate(task.dueDate!),
                  hintColor: task.isOverdue ? scheme.error : null,
                ),
                const Divider(height: 24),
                _DetailRow(
                  icon: Icons.add_circle_outline,
                  label: 'Created',
                  value: DateFormatting.withTime(task.createdAt),
                ),
                const Divider(height: 24),
                _DetailRow(
                  icon: Icons.update,
                  label: 'Last updated',
                  value: DateFormatting.withTime(task.updatedAt),
                  hint: DateFormatting.relativeTime(task.updatedAt),
                ),
                const Divider(height: 24),
                _DetailRow(
                  icon: Icons.fingerprint,
                  label: 'Task ID',
                  value: task.id,
                  monospace: true,
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: _CompletionBar(
        task: task,
        onToggle: () => provider.toggleCompletion(task),
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    TaskProvider provider,
    Task task,
  ) async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete task?'),
        content: Text('“${task.title}” will be removed from this device and '
            'from Firestore.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              minimumSize: const Size(88, 44),
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    await provider.deleteTask(task);
    navigator.pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text('Deleted “${task.title}”'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => provider.restoreTask(task),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 8),
          child: Text(
            title.toUpperCase(),
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              letterSpacing: 0.9,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(width: double.infinity, child: child),
          ),
        ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
    this.hint,
    this.hintColor,
    this.monospace = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? hint;
  final Color? hintColor;
  final bool monospace;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: scheme.onSurfaceVariant),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                value,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  fontFamily: monospace ? 'monospace' : null,
                  fontSize: monospace ? 12 : null,
                ),
              ),
              if (hint != null) ...[
                const SizedBox(height: 2),
                Text(
                  hint!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: hintColor ?? scheme.onSurfaceVariant,
                    fontWeight: hintColor != null ? FontWeight.w600 : null,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.isCompleted});

  final bool isCompleted;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = isCompleted ? const Color(0xFF2E9E6B) : scheme.primary;

    return _MetaPill(
      icon: isCompleted ? Icons.check_circle : Icons.schedule,
      label: isCompleted ? 'Completed' : 'Pending',
      color: color,
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _CompletionBar extends StatelessWidget {
  const _CompletionBar({required this.task, required this.onToggle});

  final Task task;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: EdgeInsets.fromLTRB(
        AppTheme.gutter,
        12,
        AppTheme.gutter,
        12 + MediaQuery.viewPaddingOf(context).bottom,
      ),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        border: Border(
          top: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: task.isCompleted
          ? OutlinedButton.icon(
              onPressed: onToggle,
              icon: const Icon(Icons.undo, size: 19),
              label: const Text('Mark as pending'),
            )
          : FilledButton.icon(
              onPressed: onToggle,
              icon: const Icon(Icons.check, size: 20),
              label: const Text('Mark as completed'),
            ),
    );
  }
}
