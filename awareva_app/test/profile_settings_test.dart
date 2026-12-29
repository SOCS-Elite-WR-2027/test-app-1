import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:awareva_app/app.dart';
import 'package:awareva_app/screens/login_screen.dart';
import 'package:awareva_app/screens/profile_screen.dart';
import 'package:awareva_app/services/auth_service.dart';
import 'package:awareva_app/state/app_state.dart';

class _InMemorySecureStore implements SecureSessionStore {
  final Map<String, String> _data = <String, String>{};

  @override
  Future<String?> read(String key) async => _data[key];

  @override
  Future<void> write(String key, String value) async => _data[key] = value;

  @override
  Future<void> delete(String key) async => _data.remove(key);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets(
    'ProfileScreen edits name safely, persists theme/notification/location settings across restart, and logs out',
    (tester) async {
      final secureStore = _InMemorySecureStore();
      final auth1 = AppAuthService(sessionStore: secureStore);
      await auth1.register(
        name: 'Alex Rivera',
        email: 'alex@example.com',
        password: 'Password1',
      );

      // 1. Launch app -> navigate to Profile tab.
      await tester.pumpWidget(
        AwarevaApp(
          key: const ValueKey('launch-1'),
          authService: auth1,
          minSplashDuration: Duration.zero,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Profile'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ProfileScreen), findsOneWidget);
      expect(find.text('Alex Rivera'), findsOneWidget);
      expect(find.text('alex@example.com'), findsOneWidget);

      // 2. Edit profile with validation, then save valid name.
      await tester.tap(find.byTooltip('Edit profile'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Full name'),
        'A',
      );
      await tester.tap(find.widgetWithText(TextButton, 'Save'));
      await tester.pumpAndSettle();
      expect(
        find.text('Full name must be at least 2 characters.'),
        findsOneWidget,
      );

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Full name'),
        'Alexandria Rivera',
      );
      await tester.tap(find.widgetWithText(TextButton, 'Save'));
      await tester.pumpAndSettle();
      expect(find.text('Alexandria Rivera'), findsOneWidget);

      // 3. Change theme to Dark, disable Notifications & Location services.
      await tester.tap(find.widgetWithText(ChoiceChip, 'Dark'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(SwitchListTile, 'Notifications'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(SwitchListTile, 'Location services'));
      await tester.pumpAndSettle();

      // 4. Simulate app restart with fresh AppState & AppAuthService.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();

      final auth2 = AppAuthService(sessionStore: secureStore);
      await tester.pumpWidget(
        AwarevaApp(
          key: const ValueKey('launch-2'),
          authService: auth2,
          minSplashDuration: Duration.zero,
        ),
      );
      await tester.pumpAndSettle();

      // Verify ThemeMode.dark persisted on MaterialApp.
      final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app.themeMode, ThemeMode.dark);

      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Profile'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Alexandria Rivera'), findsOneWidget);
      final notifSwitch = tester.widget<SwitchListTile>(
        find.widgetWithText(SwitchListTile, 'Notifications'),
      );
      final locSwitch = tester.widget<SwitchListTile>(
        find.widgetWithText(SwitchListTile, 'Location services'),
      );
      expect(notifSwitch.value, isFalse);
      expect(locSwitch.value, isFalse);

      // Verify AppState reload also reflects persisted settings.
      final reloaded = AppState();
      await reloaded.load();
      expect(reloaded.settings.themeMode, ThemeMode.dark);
      expect(reloaded.settings.notificationsEnabled, isFalse);
      expect(reloaded.settings.locationEnabled, isFalse);

      // 5. Sign out -> returns to LoginScreen.
      await tester.ensureVisible(
        find.widgetWithText(TextButton, 'Sign out'),
      );
      await tester.tap(find.widgetWithText(TextButton, 'Sign out'));
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
    },
  );
}
