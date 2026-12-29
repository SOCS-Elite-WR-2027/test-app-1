import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:awareva_app/models/reminder.dart';
import 'package:awareva_app/theme/app_theme.dart';
import 'package:awareva_app/utils/analytics_helpers.dart';
import 'package:awareva_app/widgets/reminder_analytics_card.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('AnalyticsHelpers computes accurate counts and weekly/monthly buckets', () {
    final now = DateTime(2026, 12, 29, 14, 0);
    final reminders = <Reminder>[
      Reminder(
        id: '1',
        title: 'Completed today',
        dueAt: DateTime(2026, 12, 29, 9, 0),
        isCompleted: true,
        createdAt: DateTime(2026, 12, 28, 9, 0),
      ),
      Reminder(
        id: '2',
        title: 'Upcoming today',
        dueAt: DateTime(2026, 12, 29, 18, 0),
        createdAt: DateTime(2026, 12, 28, 9, 0),
      ),
      Reminder(
        id: '3',
        title: 'Overdue yesterday',
        dueAt: DateTime(2026, 12, 28, 12, 0),
        createdAt: DateTime(2026, 12, 27, 9, 0),
      ),
      Reminder(
        id: '4',
        title: 'Pending no due date',
        createdAt: DateTime(2026, 12, 10, 9, 0),
      ),
    ];

    final summary = AnalyticsHelpers.compute(reminders, now: now);

    expect(summary.total, 4);
    expect(summary.completed, 1);
    expect(summary.upcoming, 1);
    expect(summary.overdue, 1);
    expect(summary.pending, 1);
    expect(summary.completionRatePercent, 25);

    expect(summary.weeklyBuckets, hasLength(7));
    expect(summary.weeklyBuckets.last.totalCount, 2);
    expect(summary.weeklyBuckets.last.completedCount, 1);

    expect(summary.monthlyBuckets, hasLength(4));
    expect(summary.monthlyBuckets[1].totalCount, 1); // Dec 10 in W2
    expect(summary.monthlyBuckets[3].totalCount, 3); // Dec 28 & 29 in W4
  });

  testWidgets('ReminderAnalyticsCard handles empty state, chart toggle, semantics, and text scaling', (
    tester,
  ) async {
    final now = DateTime(2026, 12, 29, 14, 0);

    // 1. Empty state.
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: ReminderAnalyticsCard(
            reminders: const <Reminder>[],
            referenceTime: now,
          ),
        ),
      ),
    );

    expect(find.text('0 total · 0% completed'), findsOneWidget);
    expect(find.text('No reminder activity yet'), findsOneWidget);

    // 2. Populated state with scalable text (1.4x) and semantic labels.
    final reminders = <Reminder>[
      Reminder(
        id: '1',
        title: 'Done',
        dueAt: DateTime(2026, 12, 29, 9, 0),
        isCompleted: true,
        createdAt: DateTime(2026, 12, 28, 9, 0),
      ),
      Reminder(
        id: '2',
        title: 'Due later',
        dueAt: DateTime(2026, 12, 29, 18, 0),
        createdAt: DateTime(2026, 12, 28, 9, 0),
      ),
    ];

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.4)),
        child: MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: ReminderAnalyticsCard(
              reminders: reminders,
              referenceTime: now,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('2 total · 50% completed'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Semantics &&
            w.properties.label ==
                'Weekly reminder chart: 1 completed of 2 total reminders',
      ),
      findsOneWidget,
    );

    // Switch to Monthly chart.
    await tester.tap(find.widgetWithText(ChoiceChip, 'Monthly'));
    await tester.pumpAndSettle();

    expect(find.text('W1'), findsOneWidget);
    expect(find.text('W4'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Semantics &&
            w.properties.label ==
                'Monthly reminder chart: 1 completed of 2 total reminders',
      ),
      findsOneWidget,
    );
  });
}
