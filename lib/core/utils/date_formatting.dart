import 'package:intl/intl.dart';

/// Date helpers shared by the list, detail and form screens.
class DateFormatting {
  const DateFormatting._();

  static final DateFormat _full = DateFormat('EEE, d MMM yyyy');
  static final DateFormat _short = DateFormat('d MMM yyyy');
  static final DateFormat _withTime = DateFormat('d MMM yyyy • HH:mm');

  static String full(DateTime date) => _full.format(date);

  static String short(DateTime date) => _short.format(date);

  static String withTime(DateTime date) => _withTime.format(date);

  /// "Today", "Tomorrow", "Yesterday", "3 days overdue" or a plain date.
  static String relativeDueDate(DateTime date) {
    final days = _daysFromToday(date);
    return switch (days) {
      0 => 'Today',
      1 => 'Tomorrow',
      -1 => 'Yesterday',
      _ when days < -1 => '${-days} days overdue',
      _ when days <= 7 => 'In $days days',
      _ => _short.format(date),
    };
  }

  /// "Synced just now" style suffix for the sync indicator.
  static String relativeTime(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inSeconds < 60) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return _short.format(time);
  }

  static int _daysFromToday(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);
    return target.difference(today).inDays;
  }
}
