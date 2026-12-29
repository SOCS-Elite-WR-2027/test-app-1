import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:awareva_app/app.dart';
import 'package:awareva_app/screens/login_screen.dart';
import 'package:awareva_app/screens/register_screen.dart';
import 'package:awareva_app/services/auth_service.dart';
import 'package:awareva_app/state/app_state.dart';
import 'package:awareva_app/theme/app_theme.dart';

class _DelayedAuthService extends AppAuthService {
  Completer<void>? pendingSignIn;

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async {
    if (pendingSignIn != null) {
      await pendingSignIn!.future;
    }
    return super.signIn(email: email, password: password);
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('LoginScreen validates empty and malformed inputs', (
    tester,
  ) async {
    final authService = AppAuthService();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: LoginScreen(authService: authService),
      ),
    );

    // Submit empty form.
    await tester.tap(find.widgetWithText(TextButton, 'Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('Email is required.'), findsOneWidget);
    expect(find.text('Password is required.'), findsOneWidget);

    // Enter invalid email and short password.
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email address'),
      'not-an-email',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'abc',
    );
    await tester.tap(find.widgetWithText(TextButton, 'Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('Enter a valid email address.'), findsOneWidget);
    expect(
      find.text('Password must be at least 8 characters.'),
      findsOneWidget,
    );

    // Enter valid email and password missing a digit.
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email address'),
      'alex@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'onlyletters',
    );
    await tester.tap(find.widgetWithText(TextButton, 'Sign in'));
    await tester.pumpAndSettle();

    expect(
      find.text('Password must include at least one letter and one number.'),
      findsOneWidget,
    );
  });

  testWidgets('RegisterScreen validates name, email, password, and confirm', (
    tester,
  ) async {
    final authService = AppAuthService();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: RegisterScreen(authService: authService),
      ),
    );

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Full name'),
      'A',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email address'),
      'bad-email',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'Pass1234',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Confirm password'),
      'Different1',
    );

    await tester.ensureVisible(
      find.widgetWithText(TextButton, 'Create account'),
    );
    await tester.tap(find.widgetWithText(TextButton, 'Create account'));
    await tester.pumpAndSettle();

    expect(
      find.text('Full name must be at least 2 characters.'),
      findsOneWidget,
    );
    expect(find.text('Enter a valid email address.'), findsOneWidget);
    expect(find.text('Passwords do not match.'), findsOneWidget);
  });

  testWidgets('Valid registration, progress indicator, wrong password, and login', (
    tester,
  ) async {
    final authService = _DelayedAuthService();
    AuthUser? registeredUser;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: RegisterScreen(
          authService: authService,
          onSuccess: (user) => registeredUser = user,
        ),
      ),
    );

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Full name'),
      'Alex Rivera',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email address'),
      'alex@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'Pass1234',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Confirm password'),
      'Pass1234',
    );

    await tester.ensureVisible(
      find.widgetWithText(TextButton, 'Create account'),
    );
    await tester.tap(find.widgetWithText(TextButton, 'Create account'));
    await tester.pumpAndSettle();

    expect(registeredUser, isNotNull);
    expect(registeredUser!.email, 'alex@example.com');
    expect(registeredUser!.displayName, 'Alex Rivera');

    await authService.signOut();

    // Test LoginScreen error state and loading progress.
    AuthUser? signedInUser;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: LoginScreen(
          authService: authService,
          onSuccess: (user) => signedInUser = user,
        ),
      ),
    );

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email address'),
      'alex@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'WrongPass9',
    );
    await tester.tap(find.widgetWithText(TextButton, 'Sign in'));
    await tester.pumpAndSettle();

    expect(
      find.text('Incorrect password. Please try again.'),
      findsOneWidget,
    );
    expect(signedInUser, isNull);

    // Valid sign in shows progress indicator while pending, then succeeds.
    authService.pendingSignIn = Completer<void>();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'Pass1234',
    );
    await tester.tap(find.widgetWithText(TextButton, 'Sign in'));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    authService.pendingSignIn!.complete();
    await tester.pumpAndSettle();

    expect(signedInUser, isNotNull);
    expect(signedInUser!.email, 'alex@example.com');
  });

  testWidgets('AwarevaApp navigates Welcome -> Login -> Register -> Welcome', (
    tester,
  ) async {
    await tester.pumpWidget(
      AwarevaApp(
        appState: AppState(),
        authService: AppAuthService(),
        useAuthGate: false,
      ),
    );

    await tester.tap(find.text('Sign in / Register'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Create an account'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Full name'),
      'Samira Patel',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email address'),
      'samira@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'Secure123',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Confirm password'),
      'Secure123',
    );

    await tester.ensureVisible(
      find.widgetWithText(TextButton, 'Create account'),
    );
    await tester.tap(find.widgetWithText(TextButton, 'Create account'));
    await tester.pumpAndSettle();

    expect(find.text('Signed in as Samira Patel'), findsOneWidget);

    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();

    expect(find.text('Sign in / Register'), findsOneWidget);
  });
}
