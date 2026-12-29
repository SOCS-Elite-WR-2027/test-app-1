import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:awareva_app/models/reminder.dart';
import 'package:awareva_app/screens/dashboard_screen.dart';
import 'package:awareva_app/services/auth_service.dart';
import 'package:awareva_app/services/local_storage.dart';
import 'package:awareva_app/state/app_state.dart';
import 'package:awareva_app/theme/app_theme.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('Empty account shows greeting, zero counts, and creates reminder', (
    tester,
  ) async {
    final appState = AppState();
    await appState.load();

    var exploredTopics = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: DashboardScreen(
          appState: appState,
          user: const AuthUser(
            uid: 'u1',
            email: 'alex@example.com',
            displayName: 'Alex Rivera',
          ),
          referenceTime: DateTime(2026, 12, 29, 9, 30),
          onExploreTopics: () => exploredTopics = true,
        ),
      ),
    );

    expect(find.text('Good morning, Alex Rivera'), findsOneWidget);
    expect(find.text('No reminders saved yet'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('summary-count-upcoming'))).data,
      '0',
    );
    expect(
      tester
          .widget<Text>(find.byKey(const Key('summary-count-completed')))
          .data,
      '0',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('summary-count-pending'))).data,
      '0',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('summary-count-overdue'))).data,
      '0',
    );

    // Quick action: Explore Topics.
    await tester.tap(find.widgetWithText(TextButton, 'Explore Topics'));
    expect(exploredTopics, isTrue);

    // Quick action: New Reminder.
    await tester.tap(find.widgetWithText(TextButton, 'New Reminder'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Title'),
      'Pick up package',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Location (optional)'),
      'Downtown Post Office',
    );
    await tester.ensureVisible(
      find.widgetWithText(TextButton, 'Save reminder'),
    );
    await tester.tap(find.widgetWithText(TextButton, 'Save reminder'));
    await tester.pumpAndSettle();

    expect(find.text('Pick up package'), findsOneWidget);
    expect(find.text('Downtown Post Office'), findsOneWidget);
    expect(appState.reminders, hasLength(1));
  });

  testWidgets(
    'Populated account renders upcoming, completed, pending, and overdue reminders from saved data',
    (tester) async {
      final referenceNow = DateTime(2026, 12, 29, 14, 0);
      final savedReminders = <Reminder>[
        Reminder(
          id: 'r1',
          title: 'Pharmacy pickup',
          locationName: 'City Pharmacy',
          dueAt: DateTime(2026, 12, 29, 16, 0),
          createdAt: DateTime(2026, 12, 28, 10, 0),
        ),
        Reminder(
          id: 'r2',
          title: 'Submit signed form',
          locationName: 'Legal Aid Office',
          dueAt: DateTime(2026, 12, 28, 12, 0),
          isCompleted: true,
          createdAt: DateTime(2026, 12, 27, 10, 0),
        ),
        Reminder(
          id: 'r3',
          title: 'Buy transit pass',
          locationName: 'Central Station',
          createdAt: DateTime(2026, 12, 28, 11, 0),
        ),
        Reminder(
          id: 'r4',
          title: 'Return library books',
          locationName: 'Public Library',
          dueAt: DateTime(2026, 12, 29, 10, 0),
          createdAt: DateTime(2026, 12, 27, 9, 0),
        ),
      ];

      SharedPreferences.setMockInitialValues(<String, Object>{
        LocalStorage.defaultKey: jsonEncode(<String, dynamic>{
          'bookmarks': <String>[],
          'bestScores': <String, int>{},
          'reminders': savedReminders.map((r) => r.toJson()).toList(),
        }),
      });

      final appState = AppState();
      await appState.load();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: DashboardScreen(
            appState: appState,
            user: const AuthUser(
              uid: 'u2',
              email: 'samira@example.com',
              displayName: 'Samira Patel',
            ),
            referenceTime: referenceNow,
          ),
        ),
      );

      expect(find.text('Good afternoon, Samira Patel'), findsOneWidget);
      expect(find.text('3 active reminders · 1 overdue'), findsOneWidget);

      // Summary counts each show 1.
      for (final status in ReminderStatus.values) {
        expect(
          tester
              .widget<Text>(find.byKey(Key('summary-count-${status.name}')))
              .data,
          '1',
        );
      }

      expect(find.text('Pharmacy pickup'), findsOneWidget);
      final listScrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('Buy transit pass'),
        200,
        scrollable: listScrollable,
      );
      expect(find.text('Buy transit pass'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Return library books'),
        200,
        scrollable: listScrollable,
      );
      expect(find.text('Return library books'), findsOneWidget);

      // Scroll back to top and filter by Overdue.
      await tester.scrollUntilVisible(
        find.byKey(const Key('summary-count-overdue')),
        -200,
        scrollable: listScrollable,
      );
      await tester.tap(find.byKey(const Key('summary-count-overdue')));
      await tester.pumpAndSettle();

      expect(find.text('Return library books'), findsOneWidget);
      expect(find.text('Pharmacy pickup'), findsNothing);

      // Mark overdue reminder complete -> moves to Completed.
      await tester.tap(find.byType(Checkbox).first);
      await tester.pumpAndSettle();

      expect(
        appState.remindersByStatus(
          ReminderStatus.completed,
          referenceTime: referenceNow,
        ),
        hasLength(2),
      );
    },
  );
}
