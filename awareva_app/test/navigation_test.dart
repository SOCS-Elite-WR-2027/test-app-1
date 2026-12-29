import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:awareva_app/models/reminder.dart';
import 'package:awareva_app/screens/dashboard_screen.dart';
import 'package:awareva_app/screens/main_shell_screen.dart';
import 'package:awareva_app/screens/map_screen.dart';
import 'package:awareva_app/services/auth_service.dart';
import 'package:awareva_app/state/app_state.dart';
import 'package:awareva_app/theme/app_theme.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets(
    'Bottom navigation switches all 5 tabs, preserves state, and handles Android back',
    (tester) async {
      final appState = AppState();
      await appState.load();
      await appState.addReminder(
        Reminder(
          id: 'r1',
          title: 'Drop off dry cleaning',
          locationName: 'Sparkle Cleaners',
          createdAt: DateTime(2026, 12, 29, 10, 0),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MainShellScreen(
            appState: appState,
            user: const AuthUser(
              uid: 'u1',
              email: 'alex@example.com',
              displayName: 'Alex Rivera',
            ),
            referenceTime: DateTime(2026, 12, 29, 12, 0),
          ),
        ),
      );

      final navBar = find.byType(NavigationBar);
      expect(navBar, findsOneWidget);
      expect(tester.widget<NavigationBar>(navBar).selectedIndex, 0);
      expect(find.byType(DashboardScreen), findsOneWidget);

      // Switch to Reminders tab and enter a search query.
      await tester.tap(
        find.descendant(of: navBar, matching: find.text('Reminders')),
      );
      await tester.pumpAndSettle();

      expect(tester.widget<NavigationBar>(navBar).selectedIndex, 1);
      await tester.enterText(
        find.widgetWithText(
          TextFormField,
          'Search reminders, categories, places…',
        ),
        'Sparkle',
      );
      await tester.pumpAndSettle();
      expect(find.text('Drop off dry cleaning'), findsOneWidget);

      // Switch to Map tab.
      await tester.tap(find.descendant(of: navBar, matching: find.text('Map')));
      await tester.pumpAndSettle();
      expect(tester.widget<NavigationBar>(navBar).selectedIndex, 2);
      expect(find.byType(MapScreen), findsOneWidget);

      // Switch to Shared tab.
      await tester.tap(
        find.descendant(of: navBar, matching: find.text('Shared')),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<NavigationBar>(navBar).selectedIndex, 3);
      expect(find.text('Shared reminders & topics'), findsOneWidget);

      // Switch to Profile tab.
      await tester.tap(
        find.descendant(of: navBar, matching: find.text('Profile')),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<NavigationBar>(navBar).selectedIndex, 4);
      expect(find.text('Alex Rivera'), findsOneWidget);
      expect(find.text('alex@example.com'), findsOneWidget);

      // Return to Reminders tab -> search query state was preserved.
      await tester.tap(
        find.descendant(of: navBar, matching: find.text('Reminders')),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<NavigationBar>(navBar).selectedIndex, 1);
      expect(find.text('Sparkle'), findsOneWidget);

      // Simulate Android system back button -> returns to Dashboard (tab 0).
      final dynamic widgetsBinding = tester.binding;
      await widgetsBinding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(tester.widget<NavigationBar>(navBar).selectedIndex, 0);
      expect(find.byType(DashboardScreen), findsOneWidget);
    },
  );
}
