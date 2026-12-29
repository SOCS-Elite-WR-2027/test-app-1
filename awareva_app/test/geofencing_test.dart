import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:awareva_app/models/reminder.dart';
import 'package:awareva_app/screens/dashboard_screen.dart';
import 'package:awareva_app/services/auth_service.dart';
import 'package:awareva_app/services/geofence_service.dart';
import 'package:awareva_app/state/app_state.dart';
import 'package:awareva_app/theme/app_theme.dart';

class _FakeGeofenceService implements GeofenceService {
  final StreamController<GeofenceEvent> controller =
      StreamController<GeofenceEvent>.broadcast();

  final List<Reminder> registered = <Reminder>[];
  final List<String> removedIds = <String>[];

  GeofenceReadiness readiness = const GeofenceReadiness(
    hasBackgroundPermission: true,
    isIgnoringBatteryOptimizations: true,
  );
  bool permissionRequested = false;
  bool batterySettingsOpened = false;

  @override
  Stream<GeofenceEvent> get events => controller.stream;

  @override
  Future<void> registerForReminder(Reminder reminder) async {
    if (!reminder.hasLocationTrigger || reminder.isCompleted) {
      await removeForReminder(reminder.id);
      return;
    }
    registered.removeWhere((r) => r.id == reminder.id);
    registered.add(reminder);
  }

  @override
  Future<void> removeForReminder(String reminderId) async {
    registered.removeWhere((r) => r.id == reminderId);
    removedIds.add(reminderId);
  }

  @override
  Future<GeofenceReadiness> checkReadiness() async => readiness;

  @override
  Future<bool> requestBackgroundPermission() async {
    permissionRequested = true;
    readiness = GeofenceReadiness(
      hasBackgroundPermission: true,
      isIgnoringBatteryOptimizations: readiness.isIgnoringBatteryOptimizations,
    );
    return true;
  }

  @override
  Future<void> openBatteryOptimizationSettings() async {
    batterySettingsOpened = true;
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('AppState registers, updates, removes geofences and receives arrival/departure events', () async {
    final geofenceService = _FakeGeofenceService();
    final appState = AppState(geofenceService: geofenceService);
    await appState.load();

    final arrivalReminder = Reminder(
      id: 'rem_arrive',
      title: 'Pick up mail',
      locationName: 'Post Office',
      savedPlaceId: 'place_1',
      latitude: 37.78,
      longitude: -122.41,
      trigger: GeofenceTrigger.arrive,
      radiusMeters: 200,
      createdAt: DateTime(2026, 12, 29, 10, 0),
    );

    // 1. Add location reminder -> registers geofence.
    await appState.addReminder(arrivalReminder);
    expect(geofenceService.registered, hasLength(1));
    expect(geofenceService.registered.first.trigger, GeofenceTrigger.arrive);

    // 2. Edit to departure -> updates registered geofence.
    await appState.updateReminder(
      arrivalReminder.copyWith(trigger: GeofenceTrigger.depart, radiusMeters: 350),
    );
    expect(geofenceService.registered.first.trigger, GeofenceTrigger.depart);
    expect(geofenceService.registered.first.radiusMeters, 350);

    // 3. Emit arrival/departure event -> AppState records lastTriggeredEvent.
    geofenceService.controller.add(
      GeofenceEvent(
        reminderId: 'rem_arrive',
        trigger: GeofenceTrigger.depart,
        timestamp: DateTime(2026, 12, 29, 11, 0),
      ),
    );
    await Future<void>.delayed(Duration.zero);
    expect(appState.lastTriggeredEvent?.reminderId, 'rem_arrive');
    expect(appState.lastTriggeredEvent?.trigger, GeofenceTrigger.depart);

    // 4. Complete reminder -> removes active geofence.
    await appState.toggleReminderCompleted('rem_arrive');
    expect(geofenceService.registered, isEmpty);
    expect(geofenceService.removedIds, contains('rem_arrive'));

    // 5. Re-open and then delete -> removes geofence again.
    await appState.toggleReminderCompleted('rem_arrive');
    expect(geofenceService.registered, hasLength(1));
    await appState.deleteReminder('rem_arrive');
    expect(geofenceService.registered, isEmpty);

    await geofenceService.controller.close();
  });

  testWidgets('Dashboard prompts for background permission and battery settings when restricted', (
    tester,
  ) async {
    final geofenceService = _FakeGeofenceService()
      ..readiness = const GeofenceReadiness(
        hasBackgroundPermission: false,
        isIgnoringBatteryOptimizations: false,
      );
    final appState = AppState(geofenceService: geofenceService);
    await appState.load();
    await appState.addReminder(
      Reminder(
        id: 'rem_1',
        title: 'Water plants',
        locationName: 'Home',
        savedPlaceId: 'place_home',
        latitude: 37.77,
        longitude: -122.41,
        trigger: GeofenceTrigger.arrive,
        radiusMeters: 150,
        createdAt: DateTime(2026, 12, 29, 10, 0),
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
    await tester.pumpAndSettle();

    expect(find.text('Background geofence setup needed'), findsOneWidget);
    expect(find.text('Allow background location'), findsOneWidget);
    expect(find.text('Battery settings'), findsOneWidget);

    await tester.tap(find.text('Allow background location'));
    await tester.pumpAndSettle();
    expect(geofenceService.permissionRequested, isTrue);

    await tester.tap(find.text('Battery settings'));
    await tester.pumpAndSettle();
    expect(geofenceService.batterySettingsOpened, isTrue);
  });
}
