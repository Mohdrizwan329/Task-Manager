import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/task.dart';
import '../../data/models/task_query.dart';
import '../providers/settings_provider.dart';
import '../providers/task_provider.dart';
import '../widgets/state_views.dart';
import '../widgets/sync_indicator.dart';
import '../widgets/task_card.dart';
import '../widgets/task_filter_bar.dart';
import 'task_detail_screen.dart';
import 'task_form_screen.dart';

/// Home screen: the searchable, filterable, sortable task list.
class TaskListScreen extends StatefulWidget {
  const TaskListScreen({super.key});

  @override
  State<TaskListScreen> createState() => _TaskListScreenState();
}

class _TaskListScreenState extends State<TaskListScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Keeps the "clear search" affordance in sync with the field's contents.
    _searchController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TaskProvider>();

    return Scaffold(
      appBar: _buildAppBar(context, provider),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(context),
        icon: const Icon(Icons.add),
        label: const Text('New task'),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            if (provider.syncStatus == SyncStatus.failed)
              _SyncNotice(
                message: provider.syncMessage ?? '',
                onRetry: () => provider.syncNow(),
              ),
            TaskFilterBar(
              controller: _searchController,
              query: provider.query,
              counts: {
                TaskFilter.all: provider.allTasks.length,
                TaskFilter.pending: provider.pendingCount,
                TaskFilter.completed: provider.completedCount,
              },
              onSearchChanged: provider.search,
              onFilterChanged: provider.setFilter,
              onSortChanged: provider.setSort,
            ),
            const SizedBox(height: 4),
            Expanded(child: _buildBody(context, provider)),
          ],
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext context, TaskProvider provider) {
    final theme = Theme.of(context);
    final settings = context.watch<SettingsProvider>();

    return AppBar(
      titleSpacing: AppTheme.gutter,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('My Tasks'),
          const SizedBox(height: 2),
          Text(
            _subtitleFor(provider),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
      actions: [
        SyncIndicator(
          status: provider.syncStatus,
          message: provider.syncMessage,
          lastSyncAt: provider.lastSyncAt,
          onTap: () => _syncAndReport(context, provider),
        ),
        IconButton(
          tooltip: 'Theme: ${settings.themeMode.name}',
          icon: Icon(switch (settings.themeMode) {
            ThemeMode.system => Icons.brightness_auto_outlined,
            ThemeMode.light => Icons.light_mode_outlined,
            ThemeMode.dark => Icons.dark_mode_outlined,
          }),
          onPressed: settings.cycleThemeMode,
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  String _subtitleFor(TaskProvider provider) {
    if (provider.status == LoadStatus.loading) return 'Loading…';
    if (provider.hasNoTasksAtAll) return 'Nothing scheduled yet';

    final parts = <String>['${provider.pendingCount} pending'];
    if (provider.overdueCount > 0) parts.add('${provider.overdueCount} overdue');
    parts.add('${provider.completedCount} done');
    return parts.join(' · ');
  }

  Widget _buildBody(BuildContext context, TaskProvider provider) {
    if (provider.status == LoadStatus.loading) {
      return const TaskListSkeleton();
    }

    if (provider.status == LoadStatus.error) {
      return StateMessage(
        icon: Icons.cloud_off_outlined,
        tone: Theme.of(context).colorScheme.error,
        title: 'Could not load your tasks',
        message: provider.error?.message ??
            'An unexpected error stopped the task list from loading.',
        actionLabel: 'Try again',
        onAction: provider.refresh,
      );
    }

    final tasks = provider.visibleTasks;

    if (tasks.isEmpty) {
      return RefreshIndicator(
        onRefresh: provider.refresh,
        // Sizing the box to the *available* height rather than a fraction of
        // the screen centres the message in what the user actually sees,
        // instead of stranding it above a block of dead space.
        child: LayoutBuilder(
          builder: (context, constraints) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              SizedBox(
                height: constraints.maxHeight,
                child: provider.hasNoTasksAtAll
                    ? StateMessage(
                        icon: Icons.checklist_rtl,
                        title: 'No tasks yet',
                        message: provider.syncStatus == SyncStatus.localOnly
                            ? 'Create your first task — it is saved on this '
                                'device straight away.'
                            : 'Create your first task and it will be saved on '
                                'this device and synced to Firestore '
                                'automatically.',
                        actionLabel: 'Create a task',
                        onAction: () => _openForm(context),
                      )
                    : StateMessage(
                        icon: Icons.search_off,
                        title: 'No matching tasks',
                        message:
                            'Nothing matches your current search and filters.',
                        actionLabel: 'Clear filters',
                        onAction: () {
                          _searchController.clear();
                          provider.clearFilters();
                        },
                      ),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: provider.refresh,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
            AppTheme.gutter, 8, AppTheme.gutter, 96),
        itemCount: tasks.length,
        separatorBuilder: (_, _) => const SizedBox(height: AppTheme.gap),
        itemBuilder: (context, index) {
          final task = tasks[index];
          return TaskCard(
            key: ValueKey(task.id),
            task: task,
            onTap: () => _openDetails(context, task),
            onToggleCompleted: () => provider.toggleCompletion(task),
            onEdit: () => _openForm(context, task: task),
            onDelete: () => _confirmDelete(context, provider, task),
          );
        },
      ),
    );
  }

  Future<void> _openForm(BuildContext context, {Task? task}) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => TaskFormScreen(task: task)),
    );
  }

  Future<void> _openDetails(BuildContext context, Task task) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TaskDetailScreen(taskId: task.id),
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    TaskProvider provider,
    Task task,
  ) async {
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

  Future<void> _syncAndReport(
      BuildContext context, TaskProvider provider) async {
    final messenger = ScaffoldMessenger.of(context);
    final result = await provider.syncNow();

    if (!context.mounted) return;

    final text = switch (result) {
      _ when !result.didRun => result.skippedReason ?? 'Sync skipped',
      _ when result.error != null => result.error!.message,
      _ when result.changedAnything =>
        'Synced — ${result.pushed} sent, ${result.pulled} received',
      _ => 'Everything is up to date',
    };

    messenger.showSnackBar(SnackBar(content: Text(text)));
  }
}

/// Inline banner shown when the last sync attempt failed, offering a retry.
class _SyncNotice extends StatelessWidget {
  const _SyncNotice({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(
          AppTheme.gutter, 4, AppTheme.gutter, 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(AppTheme.radiusSm + 2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, size: 18, color: scheme.onErrorContainer),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.4,
                color: scheme.onErrorContainer,
              ),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            style: TextButton.styleFrom(
              foregroundColor: scheme.onErrorContainer,
              visualDensity: VisualDensity.compact,
            ),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}
