import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:awareva_app/models/reminder.dart';
import 'package:awareva_app/screens/dashboard_screen.dart';
import 'package:awareva_app/screens/reminder_detail_screen.dart';
import 'package:awareva_app/services/auth_service.dart';
import 'package:awareva_app/services/geofence_service.dart';
import 'package:awareva_app/services/notification_service.dart';
import 'package:awareva_app/state/app_state.dart';
import 'package:awareva_app/theme/app_theme.dart';

class _TrackingNotificationService implements NotificationService {
  final StreamController<String> _taps = StreamController<String>.broadcast();
  final List<Reminder> synced = <Reminder>[];
  final List<String> canceled = <String>[];

  @override
  Stream<String> get notificationTaps => _taps.stream;

  @override
  Future<String?> initialize() async => null;

  @override
  Future<void> syncTimeReminder(Reminder reminder) async {
    synced.add(reminder);
  }

  @override
  Future<void> showLocationTriggered(Reminder reminder) async {}

  @override
  Future<void> cancelForReminder(String reminderId) async {
    canceled.add(reminderId);
  }

  @override
  Future<void> dispose() async {
    await _taps.close();
  }
}

class _NoopGeofenceService implements GeofenceService {
  @override
  Stream<GeofenceEvent> get events => const Stream<GeofenceEvent>.empty();

  @override
  Future<void> registerForReminder(Reminder reminder) async {}

  @override
  Future<void> removeForReminder(String reminderId) async {}

  @override
  Future<GeofenceReadiness> checkReadiness() async => const GeofenceReadiness(
        hasBackgroundPermission: true,
        isIgnoringBatteryOptimizations: true,
      );

  @override
  Future<bool> requestBackgroundPermission() async => true;

  @override
  Future<void> openBatteryOptimizationSettings() async {}
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('RecurrenceRule computes next local-time occurrences and clamps month ends', () {
    final anchor = DateTime(2026, 1, 31, 9, 15);
    final ref = DateTime(2026, 2, 1, 10, 0);

    final oneTime = Reminder(
      id: '1',
      title: 'Once',
      dueAt: anchor,
      recurrence: RecurrenceRule.oneTime,
      createdAt: anchor,
    );
    expect(oneTime.nextOccurrenceAfter(ref), isNull);

    final daily = oneTime.copyWith(recurrence: RecurrenceRule.daily);
    expect(daily.nextOccurrenceAfter(ref), DateTime(2026, 2, 2, 9, 15));

    final weekly = oneTime.copyWith(recurrence: RecurrenceRule.weekly);
    expect(weekly.nextOccurrenceAfter(ref), DateTime(2026, 2, 7, 9, 15));

    final monthly = oneTime.copyWith(recurrence: RecurrenceRule.monthly);
    expect(monthly.nextOccurrenceAfter(ref), DateTime(2026, 2, 28, 9, 15));

    final custom = oneTime.copyWith(
      recurrence: RecurrenceRule.custom,
      customIntervalDays: 3,
    );
    expect(custom.nextOccurrenceAfter(ref), DateTime(2026, 2, 3, 9, 15));

    final paused = daily.copyWith(isPaused: true);
    expect(paused.nextOccurrenceAfter(ref), isNull);
  });

  testWidgets(
    'Create custom repeat, edit to weekly, pause/resume, and cancel repeat',
    (tester) async {
      final notifications = _TrackingNotificationService();
      final appState = AppState(
        geofenceService: _NoopGeofenceService(),
        notificationService: notifications,
      );
      await appState.load();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: DashboardScreen(
            appState: appState,
            user: const AuthUser(uid: 'u1', email: 'alex@example.com'),
          ),
        ),
      );

      // 1. Open New Reminder, pick Custom repeat, validate invalid interval.
      await tester.tap(find.widgetWithText(TextButton, 'New Reminder'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Title'),
        'Take vitamins',
      );

      final sheetScrollable = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(SingleChildScrollView),
      );
      await tester.drag(sheetScrollable, const Offset(0, -500));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Custom'));
      await tester.tap(find.widgetWithText(ChoiceChip, 'Custom'));
      await tester.pumpAndSettle();

      await tester.drag(sheetScrollable, const Offset(0, -250));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Repeat every (days)'),
        '0',
      );
      await tester.tap(find.widgetWithText(TextButton, 'Save reminder'));
      await tester.pumpAndSettle();

      expect(
        find.text('Enter a number of days between 1 and 365.'),
        findsOneWidget,
      );

      // Enter valid interval (5 days) and save.
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Repeat every (days)'),
        '5',
      );
      await tester.tap(find.widgetWithText(TextButton, 'Save reminder'));
      await tester.pumpAndSettle();

      expect(appState.reminders, hasLength(1));
      expect(appState.reminders.first.recurrence, RecurrenceRule.custom);
      expect(appState.reminders.first.customIntervalDays, 5);

      // 2. Open detail screen and edit to Weekly.
      await tester.tap(find.text('Take vitamins'));
      await tester.pumpAndSettle();

      expect(find.byType(ReminderDetailScreen), findsOneWidget);
      expect(find.text('Every 5 days'), findsOneWidget);

      await tester.tap(find.widgetWithText(TextButton, 'Edit reminder'));
      await tester.pumpAndSettle();

      await tester.drag(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byType(SingleChildScrollView),
        ),
        const Offset(0, -350),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ChoiceChip, 'Weekly'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.widgetWithText(TextButton, 'Update reminder'),
      );
      await tester.tap(find.widgetWithText(TextButton, 'Update reminder'));
      await tester.pumpAndSettle();

      expect(find.text('Weekly'), findsOneWidget);
      expect(appState.reminders.first.recurrence, RecurrenceRule.weekly);

      // 3. Pause repeat -> cancels notification & shows Resume repeat.
      await tester.ensureVisible(
        find.widgetWithText(TextButton, 'Pause repeat'),
      );
      await tester.tap(find.widgetWithText(TextButton, 'Pause repeat'));
      await tester.pumpAndSettle();

      expect(appState.reminders.first.isPaused, isTrue);
      expect(find.text('Weekly (Paused)'), findsOneWidget);
      expect(find.text('Resume repeat'), findsOneWidget);
      expect(notifications.canceled, contains(appState.reminders.first.id));

      // Resume repeat.
      await tester.tap(find.widgetWithText(TextButton, 'Resume repeat'));
      await tester.pumpAndSettle();
      expect(appState.reminders.first.isPaused, isFalse);
      expect(find.text('Pause repeat'), findsOneWidget);

      // 4. Cancel repeat -> reverts to One-time and hides repeat controls.
      await tester.ensureVisible(
        find.widgetWithText(TextButton, 'Cancel repeat'),
      );
      await tester.tap(find.widgetWithText(TextButton, 'Cancel repeat'));
      await tester.pumpAndSettle();

      expect(appState.reminders.first.recurrence, RecurrenceRule.oneTime);
      expect(find.text('Pause repeat'), findsNothing);
      expect(find.text('Cancel repeat'), findsNothing);

      final reloaded = AppState();
      await reloaded.load();
      expect(reloaded.reminders.first.recurrence, RecurrenceRule.oneTime);
    },
  );
}
