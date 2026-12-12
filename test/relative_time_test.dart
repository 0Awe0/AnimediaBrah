import 'package:flutter_test/flutter_test.dart';

import 'package:animediabrah/core/utils/relative_time.dart';

void main() {
  final now = DateTime(2026, 5, 20, 12);

  group('relativeTime', () {
    test('describes the first minute as just now', () {
      expect(
        relativeTime(now.subtract(const Duration(seconds: 30)), now: now),
        'Just now',
      );
      expect(
        relativeTime(now.add(const Duration(minutes: 2)), now: now),
        'Just now',
      );
    });

    test('counts minutes, hours, and days', () {
      expect(
        relativeTime(now.subtract(const Duration(minutes: 12)), now: now),
        '12m ago',
      );
      expect(
        relativeTime(now.subtract(const Duration(hours: 5)), now: now),
        '5h ago',
      );
      expect(
        relativeTime(now.subtract(const Duration(days: 3)), now: now),
        '3d ago',
      );
    });

    test('falls back to a short date after a week', () {
      expect(relativeTime(DateTime(2026, 5, 1), now: now), 'May 1');
      expect(relativeTime(DateTime(2025, 12, 24), now: now), 'Dec 24, 2025');
    });
  });

  group('historyDayLabel', () {
    test('names today and yesterday', () {
      expect(historyDayLabel(now, now: now), 'Today');
      expect(
        historyDayLabel(now.subtract(const Duration(days: 1)), now: now),
        'Yesterday',
      );
    });

    test('groups the rest of the week together', () {
      expect(
        historyDayLabel(now.subtract(const Duration(days: 4)), now: now),
        'Earlier this week',
      );
    });

    test('shows a date for older entries', () {
      expect(historyDayLabel(DateTime(2026, 4, 2), now: now), 'Apr 2');
      expect(historyDayLabel(DateTime(2024, 8, 9), now: now), 'Aug 9, 2024');
    });
  });
}
