import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:awareva_app/app.dart';
import 'package:awareva_app/screens/login_screen.dart';
import 'package:awareva_app/screens/topic_list_screen.dart';
import 'package:awareva_app/services/auth_service.dart';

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
    'Signed-out launch opens login; persisted session opens dashboard; logout returns to login',
    (tester) async {
      final secureStore = _InMemorySecureStore();

      // 1. Cold start while signed out -> opens LoginScreen.
      await tester.pumpWidget(
        AwarevaApp(
          key: const ValueKey('cold-start-1'),
          authService: AppAuthService(sessionStore: secureStore),
          minSplashDuration: Duration.zero,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byType(TopicListScreen), findsNothing);

      // Register a new user -> transitions to dashboard (TopicListScreen).
      await tester.tap(find.text('Create an account'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Full name'),
        'Jordan Lee',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email address'),
        'jordan@example.com',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Password'),
        'SecurePass1',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Confirm password'),
        'SecurePass1',
      );
      await tester.ensureVisible(
        find.widgetWithText(TextButton, 'Create account'),
      );
      await tester.tap(find.widgetWithText(TextButton, 'Create account'));
      await tester.pumpAndSettle();

      expect(find.byType(TopicListScreen), findsOneWidget);
      expect(
        await secureStore.read(AppAuthService.sessionStorageKey),
        isNotNull,
      );

      // 2. Simulate app close & device restart with a fresh AppAuthService.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();

      await tester.pumpWidget(
        AwarevaApp(
          key: const ValueKey('cold-start-2'),
          authService: AppAuthService(sessionStore: secureStore),
          minSplashDuration: Duration.zero,
        ),
      );
      await tester.pumpAndSettle();

      // Signed-in user lands directly on the dashboard.
      expect(find.byType(TopicListScreen), findsOneWidget);
      expect(find.byType(LoginScreen), findsNothing);

      // 3. Logout from dashboard -> clears session and returns to LoginScreen.
      await tester.tap(find.byTooltip('Sign out'));
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(
        await secureStore.read(AppAuthService.sessionStorageKey),
        isNull,
      );

      // 4. Relaunch after logout -> stays on LoginScreen.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();

      await tester.pumpWidget(
        AwarevaApp(
          key: const ValueKey('cold-start-3'),
          authService: AppAuthService(sessionStore: secureStore),
          minSplashDuration: Duration.zero,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byType(TopicListScreen), findsNothing);
    },
  );
}
