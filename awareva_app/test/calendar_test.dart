import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:awareva_app/models/reminder.dart';
import 'package:awareva_app/screens/calendar_screen.dart';
import 'package:awareva_app/state/app_state.dart';
import 'package:awareva_app/theme/app_theme.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets(
    'Monthly calendar marks dates, navigates months, shows day reminders, and creates a new reminder',
    (tester) async {
      final appState = AppState();
      await appState.load();

      await appState.addReminder(
        Reminder(
          id: 'r_dec_15',
          title: 'Year-end review',
          dueAt: DateTime(2026, 12, 15, 10, 0),
          createdAt: DateTime(2026, 12, 1, 9, 0),
        ),
      );
      await appState.addReminder(
        Reminder(
          id: 'r_jan_10',
          title: 'New Year planning',
          dueAt: DateTime(2027, 1, 10, 9, 0),
          createdAt: DateTime(2026, 12, 1, 9, 0),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: CalendarScreen(
            appState: appState,
            initialMonth: DateTime(2026, 12, 1),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // December 2026 is visible and day 15 has a marker dot.
      expect(find.text('December 2026'), findsOneWidget);
      expect(find.byKey(const Key('calendar-dot-15')), findsOneWidget);
      expect(find.byKey(const Key('calendar-dot-10')), findsNothing);

      // Select Dec 15 -> shows 'Year-end review'.
      await tester.tap(find.byKey(const Key('calendar-day-15')));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(find.text('Year-end review'), 200);
      expect(find.text('December 15, 2026'), findsOneWidget);
      expect(find.text('Year-end review'), findsOneWidget);

      // Scroll back up and navigate to January 2027 -> day 10 has a marker dot.
      await tester.scrollUntilVisible(find.byTooltip('Next month'), -200);
      await tester.tap(find.byTooltip('Next month'));
      await tester.pumpAndSettle();

      expect(find.text('January 2027'), findsOneWidget);
      expect(find.byKey(const Key('calendar-dot-10')), findsOneWidget);

      await tester.tap(find.byKey(const Key('calendar-day-10')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('New Year planning'), 200);
      expect(find.text('January 10, 2027'), findsOneWidget);
      expect(find.text('New Year planning'), findsOneWidget);

      // Navigate back to December 2026 and create a reminder on Dec 20.
      await tester.scrollUntilVisible(find.byTooltip('Previous month'), -200);
      await tester.tap(find.byTooltip('Previous month'));
      await tester.pumpAndSettle();
      expect(find.text('December 2026'), findsOneWidget);

      await tester.tap(find.byKey(const Key('calendar-day-20')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('No reminders on this date'),
        200,
      );
      expect(find.text('No reminders on this date'), findsOneWidget);

      await tester.ensureVisible(
        find.widgetWithText(TextButton, 'New reminder'),
      );
      await tester.tap(find.widgetWithText(TextButton, 'New reminder'));
      await tester.pumpAndSettle();

      // Pre-populated with 2026-12-20.
      expect(find.text('2026-12-20'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Title'),
        'Winter solstice dinner',
      );
      await tester.ensureVisible(
        find.widgetWithText(TextButton, 'Save reminder'),
      );
      await tester.tap(find.widgetWithText(TextButton, 'Save reminder'));
      await tester.pumpAndSettle();

      expect(find.text('Winter solstice dinner'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const Key('calendar-dot-20')),
        -200,
      );
      expect(find.byKey(const Key('calendar-dot-20')), findsOneWidget);
    },
  );
}
