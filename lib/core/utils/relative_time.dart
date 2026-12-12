/// Friendly, dependency-free relative timestamps for history and updates.
const List<String> _monthNames = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// "Just now", "12m ago", "3h ago", "2d ago", then a short date.
String relativeTime(DateTime time, {DateTime? now}) {
  final current = now ?? DateTime.now();
  final difference = current.difference(time);

  if (difference.isNegative || difference.inSeconds < 60) {
    return 'Just now';
  }
  if (difference.inMinutes < 60) {
    return '${difference.inMinutes}m ago';
  }
  if (difference.inHours < 24) {
    return '${difference.inHours}h ago';
  }
  if (difference.inDays < 7) {
    return '${difference.inDays}d ago';
  }

  final sameYear = time.year == current.year;
  final month = _monthNames[time.month - 1];
  return sameYear ? '$month ${time.day}' : '$month ${time.day}, ${time.year}';
}

/// "Today", "Yesterday", then a friendly calendar date for older entries.
String historyDayLabel(DateTime time, {DateTime? now}) {
  final current = now ?? DateTime.now();
  final today = DateTime(current.year, current.month, current.day);
  final day = DateTime(time.year, time.month, time.day);
  final difference = today.difference(day).inDays;

  if (difference <= 0) {
    return 'Today';
  }
  if (difference == 1) {
    return 'Yesterday';
  }
  if (difference < 7) {
    return 'Earlier this week';
  }

  final month = _monthNames[time.month - 1];
  return time.year == current.year
      ? '$month ${time.day}'
      : '$month ${time.day}, ${time.year}';
}
