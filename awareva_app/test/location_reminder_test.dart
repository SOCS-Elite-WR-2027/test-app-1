import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:awareva_app/models/reminder.dart';
import 'package:awareva_app/models/saved_place.dart';
import 'package:awareva_app/screens/dashboard_screen.dart';
import 'package:awareva_app/screens/reminder_detail_screen.dart';
import 'package:awareva_app/services/auth_service.dart';
import 'package:awareva_app/state/app_state.dart';
import 'package:awareva_app/theme/app_theme.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('Validates missing saved place when location trigger is enabled', (
    tester,
  ) async {
    final appState = AppState();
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

    await tester.tap(find.widgetWithText(TextButton, 'New Reminder'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Title'),
      'Buy groceries',
    );
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.widgetWithText(TextButton, 'Save reminder'),
    );
    await tester.tap(find.widgetWithText(TextButton, 'Save reminder'));
    await tester.pumpAndSettle();

    expect(find.text('Save a place on the Map first.'), findsOneWidget);
    expect(appState.reminders, isEmpty);
  });

  testWidgets(
    'Create and edit location reminder with saved place, arrival/departure, and geofence radius',
    (tester) async {
      final appState = AppState();
      await appState.load();
      await appState.addSavedPlace(
        SavedPlace(
          id: 'place_office',
          name: 'Main Office',
          address: '100 Market St',
          latitude: 37.7897,
          longitude: -122.4014,
          radiusMeters: 300,
          createdAt: DateTime(2026, 12, 29, 9, 0),
        ),
      );
      await appState.addSavedPlace(
        SavedPlace(
          id: 'place_home',
          name: 'Home',
          address: '50 Oak St',
          latitude: 37.7750,
          longitude: -122.4190,
          radiusMeters: 150,
          createdAt: DateTime(2026, 12, 29, 9, 5),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: DashboardScreen(
            appState: appState,
            user: const AuthUser(uid: 'u1', email: 'alex@example.com'),
          ),
        ),
      );

      // 1. Create a location reminder triggered On departure.
      await tester.tap(find.widgetWithText(TextButton, 'New Reminder'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Title'),
        'Lock office door',
      );
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();

      // Default selects first saved place (Home). Switch to Main Office.
      await tester.tap(find.byType(DropdownButtonFormField<SavedPlace>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Main Office').last);
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ChoiceChip, 'On departure'));
      await tester.pumpAndSettle();

      // Adjust geofence radius slider.
      await tester.drag(find.byType(Slider), const Offset(100, 0));
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.widgetWithText(TextButton, 'Save reminder'),
      );
      await tester.tap(find.widgetWithText(TextButton, 'Save reminder'));
      await tester.pumpAndSettle();

      expect(appState.reminders, hasLength(1));
      final created = appState.reminders.first;
      expect(created.title, 'Lock office door');
      expect(created.savedPlaceId, 'place_office');
      expect(created.locationName, 'Main Office');
      expect(created.trigger, GeofenceTrigger.depart);
      expect(created.radiusMeters, greaterThan(300));
      expect(created.hasLocationTrigger, isTrue);

      // 2. Open detail screen, verify trigger & radius display, and edit to On arrival.
      await tester.tap(find.text('Lock office door'));
      await tester.pumpAndSettle();

      expect(find.byType(ReminderDetailScreen), findsOneWidget);
      expect(find.textContaining('On departure'), findsOneWidget);

      await tester.tap(find.widgetWithText(TextButton, 'Edit reminder'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ChoiceChip, 'On arrival'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.widgetWithText(TextButton, 'Update reminder'),
      );
      await tester.tap(find.widgetWithText(TextButton, 'Update reminder'));
      await tester.pumpAndSettle();

      expect(find.textContaining('On arrival'), findsOneWidget);

      final reloaded = AppState();
      await reloaded.load();
      expect(reloaded.reminders.first.trigger, GeofenceTrigger.arrive);
      expect(reloaded.reminders.first.savedPlaceId, 'place_office');
    },
  );
}
