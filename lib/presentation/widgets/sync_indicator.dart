import 'package:flutter/material.dart';

import '../../core/utils/date_formatting.dart';
import '../providers/task_provider.dart';

/// App-bar pill that reports the current sync state at a glance and lets the
/// user force a sync by tapping it.
class SyncIndicator extends StatelessWidget {
  const SyncIndicator({
    super.key,
    required this.status,
    required this.message,
    required this.lastSyncAt,
    required this.onTap,
  });

  final SyncStatus status;
  final String? message;
  final DateTime? lastSyncAt;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (icon, color, label) = _appearance(scheme);

    return Tooltip(
      message: message ??
          (lastSyncAt == null
              ? 'Not synced yet'
              : 'Last synced ${DateFormatting.relativeTime(lastSyncAt!)}'),
      child: InkWell(
        onTap: status == SyncStatus.syncing ? null : onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (status == SyncStatus.syncing)
                SizedBox(
                  width: 13,
                  height: 13,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation(color),
                  ),
                )
              else
                Icon(icon, size: 15, color: color),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  (IconData, Color, String) _appearance(ColorScheme scheme) {
    return switch (status) {
      SyncStatus.synced => (
          Icons.cloud_done_outlined,
          scheme.primary,
          'Synced',
        ),
      SyncStatus.syncing => (
          Icons.sync,
          scheme.primary,
          'Syncing',
        ),
      SyncStatus.offline => (
          Icons.cloud_off_outlined,
          scheme.onSurfaceVariant,
          'Offline',
        ),
      SyncStatus.failed => (
          Icons.error_outline,
          scheme.error,
          'Sync failed',
        ),
      SyncStatus.localOnly => (
          Icons.sd_storage_outlined,
          scheme.onSurfaceVariant,
          'Local',
        ),
    };
  }
}
