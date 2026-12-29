import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:awareva_app/models/reminder.dart';
import 'package:awareva_app/screens/main_shell_screen.dart';
import 'package:awareva_app/services/auth_service.dart';
import 'package:awareva_app/state/app_state.dart';
import 'package:awareva_app/theme/app_theme.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets(
    'Supports Shopping, College, Work, Personal, custom categories, search, sort, and filters on real data',
    (tester) async {
      final referenceNow = DateTime(2026, 12, 29, 14, 0);
      final appState = AppState();
      await appState.load();

      await appState.addReminder(
        Reminder(
          id: 'r_shop',
          title: 'Buy milk and bread',
          category: ReminderCategories.shopping,
          priority: ReminderPriority.low,
          dueAt: DateTime(2026, 12, 29, 18, 0),
          createdAt: DateTime(2026, 12, 28, 9, 0),
        ),
      );
      await appState.addReminder(
        Reminder(
          id: 'r_college',
          title: 'Submit physics assignment',
          category: ReminderCategories.college,
          priority: ReminderPriority.high,
          dueAt: DateTime(2026, 12, 29, 10, 0),
          createdAt: DateTime(2026, 12, 28, 10, 0),
        ),
      );
      await appState.addReminder(
        Reminder(
          id: 'r_work',
          title: 'Prepare sprint demo',
          category: ReminderCategories.work,
          priority: ReminderPriority.medium,
          dueAt: DateTime(2026, 12, 31, 15, 0),
          createdAt: DateTime(2026, 12, 28, 11, 0),
        ),
      );
      await appState.addReminder(
        Reminder(
          id: 'r_personal',
          title: 'Call parents',
          category: ReminderCategories.personal,
          priority: ReminderPriority.high,
          isCompleted: true,
          createdAt: DateTime(2026, 12, 28, 12, 0),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MainShellScreen(
            appState: appState,
            user: const AuthUser(uid: 'u1', email: 'alex@example.com'),
            referenceTime: referenceNow,
          ),
        ),
      );

      // Navigate to Reminders tab.
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Reminders'),
        ),
      );
      await tester.pumpAndSettle();

      // Built-in categories are visible.
      expect(find.widgetWithText(ChoiceChip, 'Shopping'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'College'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'Work'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'Personal'), findsOneWidget);

      // 1. Create a custom category ("Fitness") via + New Reminder sheet.
      await tester.tap(find.byTooltip('New reminder'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Title'),
        'Evening run',
      );
      await tester.ensureVisible(find.widgetWithText(ActionChip, 'Custom'));
      await tester.tap(find.widgetWithText(ActionChip, 'Custom'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Category name'),
        'Fitness',
      );
      await tester.tap(find.widgetWithText(TextButton, 'Add'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.widgetWithText(TextButton, 'Save reminder'),
      );
      await tester.tap(find.widgetWithText(TextButton, 'Save reminder'));
      await tester.pumpAndSettle();

      expect(appState.allCategories, contains('Fitness'));
      expect(find.widgetWithText(ChoiceChip, 'Fitness'), findsOneWidget);

      // 2. Filter by Category (College).
      await tester.tap(find.widgetWithText(ChoiceChip, 'College'));
      await tester.pumpAndSettle();
      expect(find.text('Submit physics assignment'), findsOneWidget);
      expect(find.text('Buy milk and bread'), findsNothing);

      // Reset to All categories.
      await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
      await tester.pumpAndSettle();

      // 3. Filter by Status (Completed).
      await tester.tap(find.widgetWithText(FilterChip, 'Completed'));
      await tester.pumpAndSettle();
      expect(find.text('Call parents'), findsOneWidget);
      expect(find.text('Prepare sprint demo'), findsNothing);
      await tester.tap(find.widgetWithText(FilterChip, 'Completed'));
      await tester.pumpAndSettle();

      // 4. Filter by Priority (High priority).
      final filterBar = find.byKey(const Key('reminders-filter-bar'));
      final filterScrollable = find.descendant(
        of: filterBar,
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        find.widgetWithText(FilterChip, 'High priority'),
        150,
        scrollable: filterScrollable,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilterChip, 'High priority'));
      await tester.pumpAndSettle();
      expect(find.text('Submit physics assignment'), findsOneWidget);
      expect(find.text('Call parents'), findsOneWidget);
      expect(find.text('Buy milk and bread'), findsNothing);
      await tester.tap(find.widgetWithText(FilterChip, 'High priority'));
      await tester.pumpAndSettle();

      // 5. Filter by Date (Today).
      await tester.scrollUntilVisible(
        find.byTooltip('Filter by date'),
        150,
        scrollable: filterScrollable,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Filter by date'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Today').last);
      await tester.pumpAndSettle();
      expect(find.text('Buy milk and bread'), findsOneWidget);
      expect(find.text('Submit physics assignment'), findsOneWidget);
      expect(find.text('Prepare sprint demo'), findsNothing);

      // Reset date filter.
      await tester.tap(find.byTooltip('Filter by date'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('All dates').last);
      await tester.pumpAndSettle();

      // 6. Search by keyword.
      await tester.enterText(
        find.widgetWithText(
          TextFormField,
          'Search reminders, categories, places…',
        ),
        'sprint',
      );
      await tester.pumpAndSettle();
      expect(find.text('Prepare sprint demo'), findsOneWidget);
      expect(find.text('Buy milk and bread'), findsNothing);

      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();

      // 7. Sort by Priority.
      await tester.tap(find.byTooltip('Sort reminders'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Priority').last);
      await tester.pumpAndSettle();
      expect(find.text('Submit physics assignment'), findsOneWidget);
    },
  );
}
