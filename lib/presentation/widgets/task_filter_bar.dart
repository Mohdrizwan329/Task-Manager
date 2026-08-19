import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/task_query.dart';

/// Search field + completion filter chips + sort selector.
///
/// Everything here runs against the in-memory list, so it costs no Firestore
/// reads and keeps working offline.
class TaskFilterBar extends StatelessWidget {
  const TaskFilterBar({
    super.key,
    required this.controller,
    required this.query,
    required this.counts,
    required this.onSearchChanged,
    required this.onFilterChanged,
    required this.onSortChanged,
  });

  final TextEditingController controller;
  final TaskQuery query;

  /// Task count per filter, shown inside the chips.
  final Map<TaskFilter, int> counts;

  final ValueChanged<String> onSearchChanged;
  final ValueChanged<TaskFilter> onFilterChanged;
  final ValueChanged<TaskSort> onSortChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
              AppTheme.gutter, 4, AppTheme.gutter, 12),
          child: TextField(
            controller: controller,
            onChanged: onSearchChanged,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Search tasks by title',
              prefixIcon: const Icon(Icons.search, size: 21),
              suffixIcon: controller.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close, size: 19),
                      tooltip: 'Clear search',
                      onPressed: () {
                        controller.clear();
                        onSearchChanged('');
                      },
                    ),
            ),
          ),
        ),
        SizedBox(
          height: 40,
          child: Row(
            children: [
              // Only the chips scroll. The sort control is pinned outside the
              // scroll view so it can never be clipped off the right edge.
              Expanded(
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.only(
                      left: AppTheme.gutter, right: 4),
                  children: [
                    for (final filter in TaskFilter.values) ...[
                      _FilterChip(
                        label: filter.label,
                        count: counts[filter] ?? 0,
                        selected: query.filter == filter,
                        onSelected: () => onFilterChanged(filter),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
              Container(
                width: 1,
                height: 20,
                margin: const EdgeInsets.symmetric(horizontal: 8),
                color: scheme.outlineVariant,
              ),
              Padding(
                padding: const EdgeInsets.only(right: AppTheme.gutter),
                // The chips are stretched to the row height by the list view;
                // match it so the sort pill lines up with them.
                child: SizedBox(
                  height: 40,
                  child: _SortButton(
                    sort: query.sort,
                    onSortChanged: onSortChanged,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return ChoiceChip(
      selected: selected,
      onSelected: (_) => onSelected(),
      backgroundColor: Theme.of(context).cardTheme.color,
      selectedColor: scheme.primary,
      side: BorderSide(
        color: selected ? scheme.primary : scheme.outlineVariant,
      ),
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13,
              color: selected ? scheme.onPrimary : scheme.onSurface,
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(
              color: selected
                  ? scheme.onPrimary.withValues(alpha: 0.22)
                  : scheme.onSurface.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '$count',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SortButton extends StatelessWidget {
  const _SortButton({required this.sort, required this.onSortChanged});

  final TaskSort sort;
  final ValueChanged<TaskSort> onSortChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return PopupMenuButton<TaskSort>(
      tooltip: 'Sort tasks',
      initialValue: sort,
      onSelected: onSortChanged,
      itemBuilder: (context) => [
        for (final option in TaskSort.values)
          PopupMenuItem(
            value: option,
            child: Row(
              children: [
                Icon(
                  option == sort
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  size: 18,
                  color: option == sort ? scheme.primary : scheme.outline,
                ),
                const SizedBox(width: 10),
                Text(option.label),
              ],
            ),
          ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: Theme.of(context).cardTheme.color,
          borderRadius: BorderRadius.circular(AppTheme.radiusLg),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.swap_vert, size: 17, color: scheme.onSurfaceVariant),
            const SizedBox(width: 6),
            Text(
              sort.label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: scheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
