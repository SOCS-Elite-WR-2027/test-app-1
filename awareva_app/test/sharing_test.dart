import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:awareva_app/models/reminder.dart';
import 'package:awareva_app/screens/reminder_detail_screen.dart';
import 'package:awareva_app/services/auth_service.dart';
import 'package:awareva_app/services/sharing_service.dart';
import 'package:awareva_app/state/app_state.dart';
import 'package:awareva_app/theme/app_theme.dart';

void main() {
  const owner = AuthUser(
    uid: 'uid_owner',
    email: 'owner@example.com',
    displayName: 'Owner',
  );
  const collaborator = AuthUser(
    uid: 'uid_collab',
    email: 'collab@example.com',
    displayName: 'Collaborator',
  );
  const stranger = AuthUser(
    uid: 'uid_stranger',
    email: 'stranger@example.com',
    displayName: 'Stranger',
  );

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'awareva.auth.users.v1': jsonEncode(<String, dynamic>{
        'owner@example.com': {'uid': 'uid_owner', 'displayName': 'Owner'},
        'collab@example.com': {
          'uid': 'uid_collab',
          'displayName': 'Collaborator',
        },
        'stranger@example.com': {
          'uid': 'uid_stranger',
          'displayName': 'Stranger',
        },
      }),
    });
  });

  test('Enforces ownership, registered-user check, and access rules', () async {
    final sharing = AppSharingService();
    final reminder = Reminder(
      id: 'rem_1',
      title: 'Shared grocery run',
      ownerId: owner.uid,
      ownerEmail: owner.email,
      createdAt: DateTime(2026, 12, 29, 10, 0),
    );

    // Unauthenticated user cannot view or invite.
    expect(sharing.canView(reminder, null), isFalse);
    expect(sharing.canManageSharing(reminder, null), isFalse);
    await expectLater(
      sharing.inviteUser(
        reminder: reminder,
        inviteeEmail: 'collab@example.com',
        actor: null,
      ),
      throwsA(isA<SharingException>()),
    );

    // Unregistered invitee is rejected.
    await expectLater(
      sharing.inviteUser(
        reminder: reminder,
        inviteeEmail: 'unknown@example.com',
        actor: owner,
      ),
      throwsA(
        isA<SharingException>().having(
          (e) => e.message,
          'message',
          'No registered user found with that email address.',
        ),
      ),
    );

    // Owner invites registered collaborator -> succeeds.
    final shared = await sharing.inviteUser(
      reminder: reminder,
      inviteeEmail: 'collab@example.com',
      actor: owner,
    );
    expect(shared.sharedWithEmails, ['collab@example.com']);
    expect(sharing.canView(shared, collaborator), isTrue);
    expect(sharing.canManageSharing(shared, collaborator), isFalse);

    // Unauthorized stranger cannot view or manage.
    expect(sharing.canView(shared, stranger), isFalse);
    await expectLater(
      sharing.inviteUser(
        reminder: shared,
        inviteeEmail: 'owner@example.com',
        actor: stranger,
      ),
      throwsA(
        isA<SharingException>().having(
          (e) => e.message,
          'message',
          'Only the reminder owner can invite collaborators.',
        ),
      ),
    );

    // Collaborator cannot invite or revoke.
    await expectLater(
      sharing.revokeUser(
        reminder: shared,
        emailToRemove: 'collab@example.com',
        actor: collaborator,
      ),
      throwsA(isA<SharingException>()),
    );
  });

  testWidgets(
    'ReminderDetailScreen allows owner to invite, restricts collaborator, and blocks unauthorized user',
    (tester) async {
      final appState = AppState();
      await appState.load();
      await appState.addReminder(
        Reminder(
          id: 'rem_shared',
          title: 'Pick up cake',
          ownerId: owner.uid,
          ownerEmail: owner.email,
          createdAt: DateTime(2026, 12, 29, 10, 0),
        ),
      );

      // 1. Owner opens detail screen and invites collaborator.
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: ReminderDetailScreen(
            reminderId: 'rem_shared',
            appState: appState,
            currentUser: owner,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.widgetWithText(TextButton, 'Share reminder'),
      );
      await tester.tap(find.widgetWithText(TextButton, 'Share reminder'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Registered user email'),
        'collab@example.com',
      );
      await tester.tap(find.widgetWithText(TextButton, 'Invite'));
      await tester.pumpAndSettle();

      expect(
        appState.reminders.first.sharedWithEmails,
        contains('collab@example.com'),
      );

      // 2. Collaborator can view & complete, but cannot edit, share, or delete.
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: ReminderDetailScreen(
            reminderId: 'rem_shared',
            appState: appState,
            currentUser: collaborator,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Pick up cake'), findsOneWidget);
      expect(find.text('Mark as completed'), findsOneWidget);
      expect(find.text('Share reminder'), findsNothing);
      expect(find.text('Edit reminder'), findsNothing);
      expect(find.text('Delete reminder'), findsNothing);

      // 3. Unauthorized user is blocked.
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: ReminderDetailScreen(
            reminderId: 'rem_shared',
            appState: appState,
            currentUser: stranger,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('You do not have access to this reminder.'),
        findsOneWidget,
      );
      expect(find.text('Pick up cake'), findsNothing);
    },
  );
}
