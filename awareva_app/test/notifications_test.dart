import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:awareva_app/app.dart';
import 'package:awareva_app/models/reminder.dart';
import 'package:awareva_app/screens/reminder_detail_screen.dart';
import 'package:awareva_app/services/auth_service.dart';
import 'package:awareva_app/services/geofence_service.dart';
import 'package:awareva_app/services/local_storage.dart';
import 'package:awareva_app/services/notification_service.dart';
import 'package:awareva_app/state/app_state.dart';

class _FakeNotificationService implements NotificationService {
  _FakeNotificationService({this.initialLaunchReminderId});

  final String? initialLaunchReminderId;
  final StreamController<String> tapController =
      StreamController<String>.broadcast();
  final Map<String, DateTime> _recentLocationAlerts = <String, DateTime>{};

  final List<Reminder> syncedTimeReminders = <Reminder>[];
  final List<Reminder> shownLocationNotifications = <Reminder>[];
  final List<String> canceledIds = <String>[];

  @override
  Stream<String> get notificationTaps => tapController.stream;

  @override
  Future<String?> initialize() async => initialLaunchReminderId;

  @override
  Future<void> syncTimeReminder(Reminder reminder) async {
    syncedTimeReminders.add(reminder);
  }

  @override
  Future<void> showLocationTriggered(Reminder reminder) async {
    final key = '${reminder.id}:${reminder.trigger.name}';
    final now = DateTime.now();
    final last = _recentLocationAlerts[key];
    if (last != null && now.difference(last) < const Duration(minutes: 2)) {
      return;
    }
    _recentLocationAlerts[key] = now;
    shownLocationNotifications.add(reminder);
  }

  @override
  Future<void> cancelForReminder(String reminderId) async {
    canceledIds.add(reminderId);
  }

  @override
  Future<void> dispose() async {
    await tapController.close();
  }
}

class _FakeGeofenceService implements GeofenceService {
  final StreamController<GeofenceEvent> controller =
      StreamController<GeofenceEvent>.broadcast();

  @override
  Stream<GeofenceEvent> get events => controller.stream;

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

class _SignedInAuthService extends AppAuthService {
  @override
  AuthUser? get currentUser => const AuthUser(
        uid: 'u1',
        email: 'alex@example.com',
        displayName: 'Alex Rivera',
      );

  @override
  Future<void> initialize() async {}
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('Time and location triggers notify once and prevent duplicate alerts', () async {
    final notifications = _FakeNotificationService();
    final geofences = _FakeGeofenceService();
    final appState = AppState(
      geofenceService: geofences,
      notificationService: notifications,
    );
    await appState.load();

    final reminder = Reminder(
      id: 'rem_loc_1',
      title: 'Pick up dry cleaning',
      locationName: 'Sparkle Cleaners',
      savedPlaceId: 'place_1',
      latitude: 37.78,
      longitude: -122.41,
      trigger: GeofenceTrigger.arrive,
      radiusMeters: 200,
      dueAt: DateTime.now().add(const Duration(hours: 2)),
      createdAt: DateTime.now(),
    );

    await appState.addReminder(reminder);
    expect(notifications.syncedTimeReminders, hasLength(1));

    // Fire duplicate geofence events back-to-back -> only 1 alert shown.
    geofences.controller.add(
      GeofenceEvent(
        reminderId: 'rem_loc_1',
        trigger: GeofenceTrigger.arrive,
        timestamp: DateTime.now(),
      ),
    );
    geofences.controller.add(
      GeofenceEvent(
        reminderId: 'rem_loc_1',
        trigger: GeofenceTrigger.arrive,
        timestamp: DateTime.now(),
      ),
    );
    await Future<void>.delayed(Duration.zero);

    expect(notifications.shownLocationNotifications, hasLength(1));
    expect(notifications.shownLocationNotifications.first.id, 'rem_loc_1');

    // Deleting cancels scheduled/displayed notifications.
    await appState.deleteReminder('rem_loc_1');
    expect(notifications.canceledIds, contains('rem_loc_1'));

    await geofences.controller.close();
  });

  testWidgets('Foreground/background notification tap opens the correct reminder', (
    tester,
  ) async {
    final notifications = _FakeNotificationService();
    final appState = AppState(
      geofenceService: _FakeGeofenceService(),
      notificationService: notifications,
    );
    await appState.load();
    await appState.addReminder(
      Reminder(
        id: 'rem_fg',
        title: 'Submit passport renewal',
        notes: 'Bring two photos',
        createdAt: DateTime(2026, 12, 29, 10, 0),
      ),
    );

    await tester.pumpWidget(
      AwarevaApp(
        appState: appState,
        authService: _SignedInAuthService(),
        useAuthGate: true,
        showSplash: false,
      ),
    );
    await tester.pumpAndSettle();

    // Simulate user tapping a notification while app is running / backgrounded.
    notifications.tapController.add('rem_fg');
    await tester.pumpAndSettle();

    expect(find.byType(ReminderDetailScreen), findsOneWidget);
    expect(find.text('Submit passport renewal'), findsOneWidget);
    expect(find.text('Bring two photos'), findsOneWidget);
  });

  testWidgets('Closed-app launch from notification tap opens ReminderDetailScreen', (
    tester,
  ) async {
    final savedReminder = Reminder(
      id: 'rem_cold',
      title: 'Water balcony plants',
      notes: 'Use plant food',
      createdAt: DateTime(2026, 12, 29, 9, 0),
    );
    SharedPreferences.setMockInitialValues(<String, Object>{
      LocalStorage.defaultKey: jsonEncode(<String, dynamic>{
        'bookmarks': <String>[],
        'bestScores': <String, int>{},
        'reminders': [savedReminder.toJson()],
      }),
    });

    final notifications =
        _FakeNotificationService(initialLaunchReminderId: 'rem_cold');
    final appState = AppState(
      geofenceService: _FakeGeofenceService(),
      notificationService: notifications,
    );

    await tester.pumpWidget(
      AwarevaApp(
        appState: appState,
        authService: _SignedInAuthService(),
        showSplash: true,
        useAuthGate: true,
        minSplashDuration: Duration.zero,
        onInitialize: (state) => state.load(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ReminderDetailScreen), findsOneWidget);
    expect(find.text('Water balcony plants'), findsOneWidget);
    expect(find.text('Use plant food'), findsOneWidget);
  });
}
