import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:awareva_app/app.dart';
import 'package:awareva_app/screens/forgot_password_screen.dart';
import 'package:awareva_app/screens/login_screen.dart';
import 'package:awareva_app/services/auth_service.dart';
import 'package:awareva_app/theme/app_theme.dart';

class _ConfigurableResetAuthService extends AppAuthService {
  Completer<void>? pendingReset;
  AuthException? nextError;
  String? lastResetEmail;

  @override
  Future<void> sendPasswordResetEmail({required String email}) async {
    lastResetEmail = email;
    if (pendingReset != null) {
      await pendingReset!.future;
    }
    if (nextError != null) {
      final err = nextError!;
      nextError = null;
      throw err;
    }
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('ForgotPasswordScreen validates empty and invalid emails', (
    tester,
  ) async {
    final authService = _ConfigurableResetAuthService();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ForgotPasswordScreen(authService: authService),
      ),
    );

    await tester.tap(find.widgetWithText(TextButton, 'Send reset link'));
    await tester.pumpAndSettle();
    expect(find.text('Email is required.'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email address'),
      'invalid-email',
    );
    await tester.tap(find.widgetWithText(TextButton, 'Send reset link'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address.'), findsOneWidget);
  });

  testWidgets(
    'ForgotPasswordScreen shows network, account, and invalid-email errors and success',
    (tester) async {
      final authService = _ConfigurableResetAuthService();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: ForgotPasswordScreen(authService: authService),
        ),
      );

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email address'),
        'alex@example.com',
      );

      // Network error
      authService.nextError = const AuthException(
        'Network error. Check your connection and try again.',
      );
      await tester.tap(find.widgetWithText(TextButton, 'Send reset link'));
      await tester.pumpAndSettle();
      expect(
        find.text('Network error. Check your connection and try again.'),
        findsOneWidget,
      );

      // Account-not-found error
      authService.nextError = const AuthException(
        'No account was found for that email address.',
      );
      await tester.tap(find.widgetWithText(TextButton, 'Send reset link'));
      await tester.pumpAndSettle();
      expect(
        find.text('No account was found for that email address.'),
        findsOneWidget,
      );

      // Backend invalid-email error
      authService.nextError = const AuthException(
        'Please enter a valid email address.',
      );
      await tester.tap(find.widgetWithText(TextButton, 'Send reset link'));
      await tester.pumpAndSettle();
      expect(
        find.text('Please enter a valid email address.'),
        findsOneWidget,
      );

      // Pending loading state -> success
      authService.pendingReset = Completer<void>();
      await tester.tap(find.widgetWithText(TextButton, 'Send reset link'));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      authService.pendingReset!.complete();
      await tester.pumpAndSettle();

      expect(authService.lastResetEmail, 'alex@example.com');
      expect(
        find.text(
          'Password reset email sent to alex@example.com. Check your inbox and spam folder.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('LoginScreen navigates to ForgotPasswordScreen with prefilled email', (
    tester,
  ) async {
    final authService = _ConfigurableResetAuthService();

    await tester.pumpWidget(
      AwarevaApp(
        authService: authService,
        minSplashDuration: Duration.zero,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email address'),
      'samira@example.com',
    );
    await tester.tap(
      find.widgetWithText(TextButton, 'Forgot password?').first,
    );
    await tester.pumpAndSettle();

    expect(find.byType(ForgotPasswordScreen), findsOneWidget);
    expect(find.text('samira@example.com'), findsOneWidget);

    await tester.tap(find.text('Back to sign in'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
  });
}
