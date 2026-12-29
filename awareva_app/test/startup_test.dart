import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:awareva_app/app.dart';
import 'package:awareva_app/screens/login_screen.dart';
import 'package:awareva_app/screens/splash_screen.dart';
import 'package:awareva_app/screens/welcome_screen.dart';
import 'package:awareva_app/state/app_state.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('Cold start shows branded splash then transitions to welcome', (
    tester,
  ) async {
    final initCompleter = Completer<void>();

    await tester.pumpWidget(
      AwarevaApp(
        appState: AppState(),
        showSplash: true,
        useAuthGate: false,
        minSplashDuration: const Duration(milliseconds: 50),
        onInitialize: (_) => initCompleter.future,
      ),
    );

    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.text('Preparing your offline workspace…'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is Image && w.semanticLabel == 'RemindMeThere logo',
      ),
      findsOneWidget,
    );

    initCompleter.complete();
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pumpAndSettle();

    expect(find.byType(WelcomeScreen), findsOneWidget);
    expect(find.text('Explore Topics'), findsOneWidget);
  });

  testWidgets('Startup error displays retryable error state and recovers', (
    tester,
  ) async {
    var attempts = 0;

    await tester.pumpWidget(
      AwarevaApp(
        appState: AppState(),
        showSplash: true,
        useAuthGate: false,
        minSplashDuration: Duration.zero,
        onInitialize: (_) async {
          attempts++;
          if (attempts == 1) {
            throw StateError('Simulated init failure');
          }
        },
      ),
    );

    await tester.pumpAndSettle();

    expect(find.byType(SplashScreen), findsOneWidget);
    expect(
      find.text('Unable to start Awareva right now. Please try again.'),
      findsOneWidget,
    );
    expect(find.text('Try again'), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(attempts, 2);
    expect(find.byType(WelcomeScreen), findsOneWidget);
  });

  testWidgets('Cold start and relaunch initialize cleanly with SharedPreferences', (
    tester,
  ) async {
    // First cold start.
    await tester.pumpWidget(
      const AwarevaApp(
        key: ValueKey('launch-1'),
        minSplashDuration: Duration.zero,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);

    // Simulate app teardown and relaunch.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();

    await tester.pumpWidget(
      const AwarevaApp(
        key: ValueKey('launch-2'),
        minSplashDuration: Duration.zero,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
  });
}
