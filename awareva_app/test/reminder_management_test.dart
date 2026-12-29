import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:awareva_app/models/reminder.dart';
import 'package:awareva_app/screens/dashboard_screen.dart';
import 'package:awareva_app/screens/reminder_detail_screen.dart';
import 'package:awareva_app/services/auth_service.dart';
import 'package:awareva_app/state/app_state.dart';
import 'package:awareva_app/theme/app_theme.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets(
    'Create, view, edit, complete, and delete reminders with validation and persistence',
    (tester) async {
      final appState = AppState();
      await appState.load();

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
          ),
        ),
      );

      // 1. Open New Reminder sheet and verify validation on empty title.
      await tester.tap(find.widgetWithText(TextButton, 'New Reminder'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.widgetWithText(TextButton, 'Save reminder'),
      );
      await tester.tap(find.widgetWithText(TextButton, 'Save reminder'));
      await tester.pumpAndSettle();

      expect(find.text('Title is required.'), findsOneWidget);

      // 2. Fill title, notes, location, category, priority, date, and time.
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Title'),
        'Annual checkup',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Notes (optional)'),
        'Bring lab report',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Location (optional)'),
        'City Clinic',
      );

      await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Shopping'));
      await tester.tap(find.widgetWithText(ChoiceChip, 'Shopping'));
      await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'High'));
      await tester.tap(find.widgetWithText(ChoiceChip, 'High'));

      // Pick date using Material date picker.
      await tester.drag(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byType(SingleChildScrollView),
        ),
        const Offset(0, -250),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pick date'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      // Pick time using Material time picker (defaults to 09:00 after date pick).
      await tester.tap(find.text('09:00'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.widgetWithText(TextButton, 'Save reminder'),
      );
      await tester.tap(find.widgetWithText(TextButton, 'Save reminder'));
      await tester.pumpAndSettle();

      expect(appState.reminders, hasLength(1));
      final created = appState.reminders.first;
      expect(created.title, 'Annual checkup');
      expect(created.notes, 'Bring lab report');
      expect(created.locationName, 'City Clinic');
      expect(created.category, ReminderCategories.shopping);
      expect(created.priority, ReminderPriority.high);
      expect(created.dueAt, isNotNull);

      // Verify persisted to SharedPreferences via a fresh AppState.
      final reloaded = AppState();
      await reloaded.load();
      expect(reloaded.reminders, hasLength(1));
      expect(reloaded.reminders.first.category, ReminderCategories.shopping);
      expect(reloaded.reminders.first.priority, ReminderPriority.high);

      // 3. View reminder details.
      await tester.tap(find.text('Annual checkup'));
      await tester.pumpAndSettle();

      expect(find.byType(ReminderDetailScreen), findsOneWidget);
      expect(find.text('Bring lab report'), findsOneWidget);
      expect(find.text('Shopping'), findsOneWidget);
      expect(find.text('High priority'), findsOneWidget);

      // 4. Edit reminder.
      await tester.tap(find.widgetWithText(TextButton, 'Edit reminder'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Title'),
        'Dental checkup',
      );
      await tester.tap(find.widgetWithText(ChoiceChip, 'Work'));
      await tester.tap(find.widgetWithText(ChoiceChip, 'Low'));
      await tester.ensureVisible(
        find.widgetWithText(TextButton, 'Update reminder'),
      );
      await tester.tap(find.widgetWithText(TextButton, 'Update reminder'));
      await tester.pumpAndSettle();

      expect(find.text('Dental checkup'), findsOneWidget);
      expect(find.text('Work'), findsOneWidget);
      expect(find.text('Low priority'), findsOneWidget);

      final afterEdit = AppState();
      await afterEdit.load();
      expect(afterEdit.reminders.first.title, 'Dental checkup');
      expect(afterEdit.reminders.first.category, ReminderCategories.work);
      expect(afterEdit.reminders.first.priority, ReminderPriority.low);

      // 5. Complete reminder.
      await tester.tap(find.widgetWithText(TextButton, 'Mark as completed'));
      await tester.pumpAndSettle();

      expect(find.text('Mark as incomplete'), findsOneWidget);
      final afterComplete = AppState();
      await afterComplete.load();
      expect(afterComplete.reminders.first.isCompleted, isTrue);

      // 6. Delete reminder via confirmation dialog.
      await tester.ensureVisible(
        find.widgetWithText(TextButton, 'Delete reminder'),
      );
      await tester.tap(find.widgetWithText(TextButton, 'Delete reminder'));
      await tester.pumpAndSettle();

      expect(find.text('Delete reminder?'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Delete'));
      await tester.pumpAndSettle();

      expect(find.byType(DashboardScreen), findsOneWidget);
      expect(appState.reminders, isEmpty);

      final afterDelete = AppState();
      await afterDelete.load();
      expect(afterDelete.reminders, isEmpty);
    },
  );
}
