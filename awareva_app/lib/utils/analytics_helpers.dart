import '../models/reminder.dart';

/// A single bar/bucket in a weekly or monthly reminder chart.
class AnalyticsBucket {
  const AnalyticsBucket({
    required this.label,
    required this.totalCount,
    required this.completedCount,
  });

  final String label;
  final int totalCount;
  final int completedCount;
}

/// Summary counts and chart buckets computed from saved [Reminder] records.
class ReminderAnalyticsSummary {
  const ReminderAnalyticsSummary({
    required this.total,
    required this.completed,
    required this.upcoming,
    required this.pending,
    required this.overdue,
    required this.completionRatePercent,
    required this.weeklyBuckets,
    required this.monthlyBuckets,
  });

  final int total;
  final int completed;
  final int upcoming;
  final int pending;
  final int overdue;
  final int completionRatePercent;
  final List<AnalyticsBucket> weeklyBuckets;
  final List<AnalyticsBucket> monthlyBuckets;
}

/// Pure helpers for computing reminder analytics from real saved records.
abstract final class AnalyticsHelpers {
  static const List<String> _weekdayNames = <String>[
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  /// Computes counts and weekly/monthly chart buckets from [reminders] at [now].
  static ReminderAnalyticsSummary compute(
    List<Reminder> reminders, {
    DateTime? now,
  }) {
    final ref = now ?? DateTime.now();
    var completed = 0;
    var upcoming = 0;
    var pending = 0;
    var overdue = 0;

    for (final r in reminders) {
      switch (r.statusAt(ref)) {
        case ReminderStatus.completed:
          completed++;
        case ReminderStatus.upcoming:
          upcoming++;
        case ReminderStatus.pending:
          pending++;
        case ReminderStatus.overdue:
          overdue++;
      }
    }

    final total = reminders.length;
    final completionRatePercent =
        total == 0 ? 0 : ((completed / total) * 100).round().clamp(0, 100);

    // Weekly: 7 days ending today (or centered on ref day).
    final startOfToday = DateTime(ref.year, ref.month, ref.day);
    final weeklyBuckets = <AnalyticsBucket>[];
    for (var offset = 6; offset >= 0; offset--) {
      final day = startOfToday.subtract(Duration(days: offset));
      var dayTotal = 0;
      var dayCompleted = 0;
      for (final r in reminders) {
        final d = r.dueAt ?? r.createdAt;
        if (d.year == day.year && d.month == day.month && d.day == day.day) {
          dayTotal++;
          if (r.isCompleted) {
            dayCompleted++;
          }
        }
      }
      weeklyBuckets.add(
        AnalyticsBucket(
          label: _weekdayNames[day.weekday - 1],
          totalCount: dayTotal,
          completedCount: dayCompleted,
        ),
      );
    }

    // Monthly: 4 week-buckets of the current month (W1..W4).
    final monthlyBuckets = <AnalyticsBucket>[];
    for (var week = 0; week < 4; week++) {
      final minDay = week * 7 + 1;
      final maxDay = week == 3 ? 31 : (week + 1) * 7;
      var weekTotal = 0;
      var weekCompleted = 0;
      for (final r in reminders) {
        final d = r.dueAt ?? r.createdAt;
        if (d.year == ref.year &&
            d.month == ref.month &&
            d.day >= minDay &&
            d.day <= maxDay) {
          weekTotal++;
          if (r.isCompleted) {
            weekCompleted++;
          }
        }
      }
      monthlyBuckets.add(
        AnalyticsBucket(
          label: 'W${week + 1}',
          totalCount: weekTotal,
          completedCount: weekCompleted,
        ),
      );
    }

    return ReminderAnalyticsSummary(
      total: total,
      completed: completed,
      upcoming: upcoming,
      pending: pending,
      overdue: overdue,
      completionRatePercent: completionRatePercent,
      weeklyBuckets: weeklyBuckets,
      monthlyBuckets: monthlyBuckets,
    );
  }
}
