import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatting.dart';
import '../../data/models/task.dart';
import '../../data/models/task_priority.dart';
import '../providers/task_provider.dart';

/// Create / edit form.
///
/// Validation lives in the form; persistence is delegated entirely to
/// [TaskProvider], which writes locally first and syncs afterwards.
class TaskFormScreen extends StatefulWidget {
  const TaskFormScreen({super.key, this.task});

  /// Null when creating a new task.
  final Task? task;

  bool get isEditing => task != null;

  @override
  State<TaskFormScreen> createState() => _TaskFormScreenState();
}

class _TaskFormScreenState extends State<TaskFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;

  late TaskPriority _priority;
  DateTime? _dueDate;
  bool _isCompleted = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final task = widget.task;
    _titleController = TextEditingController(text: task?.title ?? '');
    _descriptionController =
        TextEditingController(text: task?.description ?? '');
    _priority = task?.priority ?? TaskPriority.medium;
    _dueDate = task?.dueDate;
    _isCompleted = task?.isCompleted ?? false;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  bool get _hasUnsavedChanges {
    final task = widget.task;
    if (task == null) {
      return _titleController.text.trim().isNotEmpty ||
          _descriptionController.text.trim().isNotEmpty ||
          _dueDate != null;
    }
    return _titleController.text.trim() != task.title ||
        _descriptionController.text.trim() != task.description ||
        _priority != task.priority ||
        _dueDate != task.dueDate ||
        _isCompleted != task.isCompleted;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return PopScope(
      canPop: !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        if (await _confirmDiscard()) navigator.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.isEditing ? 'Edit task' : 'New task'),
        ),
        body: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
                AppTheme.gutter, 8, AppTheme.gutter, 120),
            children: [
              _Label('Title', required: true),
              TextFormField(
                controller: _titleController,
                textInputAction: TextInputAction.next,
                textCapitalization: TextCapitalization.sentences,
                maxLength: 80,
                autofocus: !widget.isEditing,
                decoration: const InputDecoration(
                  hintText: 'e.g. Prepare the quarterly report',
                  counterText: '',
                ),
                validator: (value) {
                  final text = value?.trim() ?? '';
                  if (text.isEmpty) return 'A title is required';
                  if (text.length < 3) {
                    return 'Use at least 3 characters';
                  }
                  if (text.length > 80) {
                    return 'Keep the title under 80 characters';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),
              _Label('Description'),
              TextFormField(
                controller: _descriptionController,
                textCapitalization: TextCapitalization.sentences,
                maxLines: 5,
                minLines: 3,
                maxLength: 500,
                decoration: const InputDecoration(
                  hintText: 'Add any details worth remembering (optional)',
                  alignLabelWithHint: true,
                ),
                validator: (value) => (value != null && value.length > 500)
                    ? 'Keep the description under 500 characters'
                    : null,
              ),
              const SizedBox(height: 12),
              _Label('Priority', required: true),
              _PrioritySelector(
                value: _priority,
                onChanged: (value) => setState(() => _priority = value),
              ),
              const SizedBox(height: 24),
              _Label('Due date'),
              _DueDateField(
                value: _dueDate,
                onPick: _pickDueDate,
                onClear: () => setState(() => _dueDate = null),
              ),
              if (widget.isEditing) ...[
                const SizedBox(height: 24),
                Card(
                  child: SwitchListTile.adaptive(
                    value: _isCompleted,
                    onChanged: (value) => setState(() => _isCompleted = value),
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    title: const Text('Mark as completed'),
                    subtitle: Text(
                      _isCompleted ? 'Task is done' : 'Task is still pending',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        bottomNavigationBar: _SaveBar(
          isSaving: _isSaving,
          label: widget.isEditing ? 'Save changes' : 'Create task',
          onSave: _submit,
        ),
      ),
    );
  }

  Future<void> _pickDueDate() async {
    final now = DateTime.now();
    final initial = _dueDate ?? now.add(const Duration(days: 1));

    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
      helpText: 'Select a due date',
    );
    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
      helpText: 'Select a due time',
    );

    setState(() {
      _dueDate = DateTime(
        date.year,
        date.month,
        date.day,
        time?.hour ?? 17,
        time?.minute ?? 0,
      );
    });
  }

  Future<bool> _confirmDiscard() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Discard changes?'),
        content: const Text('Your edits to this task will be lost.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep editing'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              minimumSize: const Size(88, 44),
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final provider = context.read<TaskProvider>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    setState(() => _isSaving = true);

    try {
      final existing = widget.task;
      if (existing == null) {
        await provider.createTask(
          title: _titleController.text,
          description: _descriptionController.text,
          priority: _priority,
          dueDate: _dueDate,
        );
      } else {
        await provider.updateTask(
          existing.copyWith(
            title: _titleController.text.trim(),
            description: _descriptionController.text.trim(),
            priority: _priority,
            dueDate: _dueDate,
            clearDueDate: _dueDate == null,
            isCompleted: _isCompleted,
          ),
        );
      }

      if (!mounted) return;
      navigator.pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            existing == null ? 'Task created' : 'Task updated',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      messenger.showSnackBar(
        SnackBar(content: Text('Could not save the task: $error')),
      );
    }
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text, {this.required = false});

  final String text;
  final bool required;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 2),
      child: Row(
        children: [
          Text(
            text,
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onSurface,
            ),
          ),
          if (required)
            Text(
              ' *',
              style: theme.textTheme.labelLarge
                  ?.copyWith(color: theme.colorScheme.error),
            ),
        ],
      ),
    );
  }
}

class _PrioritySelector extends StatelessWidget {
  const _PrioritySelector({required this.value, required this.onChanged});

  final TaskPriority value;
  final ValueChanged<TaskPriority> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Row(
      children: [
        for (final priority in TaskPriority.values) ...[
          Expanded(
            child: InkWell(
              onTap: () => onChanged(priority),
              borderRadius: BorderRadius.circular(AppTheme.radiusSm + 2),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: priority == value
                      ? priority.color.withValues(alpha: 0.12)
                      : Theme.of(context).cardTheme.color,
                  borderRadius: BorderRadius.circular(AppTheme.radiusSm + 2),
                  border: Border.all(
                    color: priority == value
                        ? priority.color
                        : scheme.outlineVariant,
                    width: priority == value ? 1.6 : 1,
                  ),
                ),
                child: Column(
                  children: [
                    Icon(
                      switch (priority) {
                        TaskPriority.low => Icons.south,
                        TaskPriority.medium => Icons.remove,
                        TaskPriority.high => Icons.priority_high,
                      },
                      size: 18,
                      color: priority == value
                          ? priority.color
                          : scheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      priority.label,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: priority == value
                            ? priority.color
                            : scheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (priority != TaskPriority.values.last) const SizedBox(width: 10),
        ],
      ],
    );
  }
}

class _DueDateField extends StatelessWidget {
  const _DueDateField({
    required this.value,
    required this.onPick,
    required this.onClear,
  });

  final DateTime? value;
  final VoidCallback onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final overdue = value != null && value!.isBefore(DateTime.now());

    return InkWell(
      onTap: onPick,
      borderRadius: BorderRadius.circular(AppTheme.radiusSm + 2),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        decoration: BoxDecoration(
          color: theme.cardTheme.color,
          borderRadius: BorderRadius.circular(AppTheme.radiusSm + 2),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Row(
          children: [
            Icon(Icons.event_outlined, size: 20, color: scheme.onSurfaceVariant),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value == null
                        ? 'No due date'
                        : DateFormatting.withTime(value!),
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: value == null
                          ? scheme.onSurfaceVariant
                          : scheme.onSurface,
                      fontWeight:
                          value == null ? FontWeight.w400 : FontWeight.w600,
                    ),
                  ),
                  if (value != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      DateFormatting.relativeDueDate(value!),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: overdue ? scheme.error : scheme.onSurfaceVariant,
                        fontWeight: overdue ? FontWeight.w600 : null,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (value != null)
              IconButton(
                tooltip: 'Remove due date',
                icon: const Icon(Icons.close, size: 19),
                onPressed: onClear,
              )
            else
              Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

class _SaveBar extends StatelessWidget {
  const _SaveBar({
    required this.isSaving,
    required this.label,
    required this.onSave,
  });

  final bool isSaving;
  final String label;
  final VoidCallback onSave;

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
      child: FilledButton(
        onPressed: isSaving ? null : onSave,
        child: isSaving
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2.2),
              )
            : Text(label),
      ),
    );
  }
}
