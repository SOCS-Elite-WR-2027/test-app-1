import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:awareva_app/models/reminder.dart';
import 'package:awareva_app/screens/map_screen.dart';
import 'package:awareva_app/services/location_service.dart';
import 'package:awareva_app/state/app_state.dart';
import 'package:awareva_app/theme/app_theme.dart';
import 'package:awareva_app/widgets/app_state_view.dart';

class _FakeLocationService implements LocationService {
  _FakeLocationService({
    this.nextLocation,
    this.nextError,
  });

  DeviceLocation? nextLocation;
  LocationException? nextError;
  int calls = 0;
  bool openedLocationSettings = false;
  bool openedAppSettings = false;

  @override
  Future<DeviceLocation> getCurrentLocation() async {
    calls++;
    if (nextError != null) {
      throw nextError!;
    }
    return nextLocation!;
  }

  @override
  Future<bool> openLocationSettings() async {
    openedLocationSettings = true;
    return true;
  }

  @override
  Future<bool> openAppSettings() async {
    openedAppSettings = true;
    return true;
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('Missing API key shows clear error state', (tester) async {
    final appState = AppState();
    await appState.load();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MapScreen(
          appState: appState,
          hasApiKey: false,
          locationService: _FakeLocationService(
            nextLocation: const DeviceLocation(latitude: 12.9716, longitude: 77.5946),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AppErrorState), findsOneWidget);
    expect(find.text('Map unavailable'), findsOneWidget);
    expect(
      find.textContaining('MAPS_API_KEY in android/local.properties'),
      findsOneWidget,
    );
  });

  testWidgets('Handles denied permission, disabled GPS, and unavailable location', (
    tester,
  ) async {
    final appState = AppState();
    await appState.load();
    final locationService = _FakeLocationService(
      nextError: const LocationException(
        LocationFailureReason.permissionDenied,
        'Location permission was denied. Allow location access to show your live position.',
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MapScreen(
          appState: appState,
          hasApiKey: true,
          locationService: locationService,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Location permission required'), findsOneWidget);
    expect(find.textContaining('Location permission was denied'), findsOneWidget);

    // Permanently denied -> shows Open app settings button.
    locationService.nextError = const LocationException(
      LocationFailureReason.permissionDeniedForever,
      'Location permission is permanently denied.',
    );
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(find.text('Open app settings'), findsOneWidget);
    await tester.tap(find.text('Open app settings'));
    expect(locationService.openedAppSettings, isTrue);

    // Disabled GPS -> shows Open GPS settings button.
    locationService.nextError = const LocationException(
      LocationFailureReason.gpsDisabled,
      'Location services (GPS) are turned off.',
    );
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(find.text('GPS is disabled'), findsOneWidget);
    expect(find.text('Open GPS settings'), findsOneWidget);
    await tester.tap(find.text('Open GPS settings'));
    expect(locationService.openedLocationSettings, isTrue);

    // Unavailable location.
    locationService.nextError = const LocationException(
      LocationFailureReason.unavailable,
      'Current location is currently unavailable.',
    );
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(find.text('Location unavailable'), findsOneWidget);
  });

  testWidgets('Shows live position, reminder pins, and refresh action updates location', (
    tester,
  ) async {
    final appState = AppState();
    await appState.load();
    await appState.addReminder(
      Reminder(
        id: 'r1',
        title: 'Pick up package',
        locationName: 'Post Office',
        latitude: 13.0827,
        longitude: 80.2707,
        createdAt: DateTime(2026, 12, 29, 10, 0),
      ),
    );

    final locationService = _FakeLocationService(
      nextLocation: const DeviceLocation(
        latitude: 13.0800,
        longitude: 80.2700,
      ),
    );
    var notifiedReady = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MapScreen(
          appState: appState,
          hasApiKey: true,
          locationService: locationService,
          mapViewBuilder: (
            context, {
            required initialCameraPosition,
            required markers,
            required mapType,
            required onMapReady,
            onMarkerMoved,
          }) {
            if (!notifiedReady) {
              notifiedReady = true;
              WidgetsBinding.instance.addPostFrameCallback((_) => onMapReady());
            }
            return Container(
              key: const Key('test-google-map'),
              child: Text(
                'Center: ${initialCameraPosition.target.latitude.toStringAsFixed(4)},'
                '${initialCameraPosition.target.longitude.toStringAsFixed(4)} '
                'Markers: ${markers.length} (${mapType.name})',
              ),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('test-google-map')), findsOneWidget);
    expect(find.text('Live position: 13.0800, 80.2700'), findsOneWidget);
    expect(find.text('1 reminder locations saved'), findsOneWidget);
    expect(find.text('2 pins'), findsOneWidget);

    // Update live position and tap Refresh.
    locationService.nextLocation = const DeviceLocation(
      latitude: 13.0950,
      longitude: 80.2850,
    );
    await tester.tap(find.byTooltip('Refresh location'));
    await tester.pumpAndSettle();

    expect(locationService.calls, 2);
    expect(find.text('Live position: 13.0950, 80.2850'), findsOneWidget);

    // Toggle map type.
    await tester.tap(find.byTooltip('Toggle map type'));
    await tester.pumpAndSettle();
    expect(find.textContaining('(hybrid)'), findsOneWidget);
  });

  testWidgets('Network failure shows error and recovers on retry', (
    tester,
  ) async {
    final appState = AppState();
    await appState.load();

    var online = false;
    var notifiedReady = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MapScreen(
          appState: appState,
          hasApiKey: true,
          locationService: _FakeLocationService(
            nextLocation: const DeviceLocation(latitude: 12.9716, longitude: 77.5946),
          ),
          isOnlineCheck: () async => online,
          mapViewBuilder: (
            context, {
            required initialCameraPosition,
            required markers,
            required mapType,
            required onMapReady,
            onMarkerMoved,
          }) {
            if (!notifiedReady) {
              notifiedReady = true;
              WidgetsBinding.instance.addPostFrameCallback((_) => onMapReady());
            }
            return Container(
              key: const Key('test-google-map'),
              child: Text('Markers: ${markers.length}'),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AppErrorState), findsOneWidget);
    expect(find.textContaining('No internet connection'), findsOneWidget);

    online = true;
    notifiedReady = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('test-google-map')), findsOneWidget);
    expect(find.text('Live position: 12.9716, 77.5946'), findsOneWidget);
  });

  testWidgets('Map loading timeout shows error state', (tester) async {
    final appState = AppState();
    await appState.load();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MapScreen(
          appState: appState,
          hasApiKey: true,
          locationService: _FakeLocationService(
            nextLocation: const DeviceLocation(latitude: 12.9716, longitude: 77.5946),
          ),
          mapLoadTimeout: const Duration(milliseconds: 50),
          mapViewBuilder: (
            context, {
            required initialCameraPosition,
            required markers,
            required mapType,
            required onMapReady,
            onMarkerMoved,
          }) {
            return const SizedBox.expand();
          },
        ),
      ),
    );

    await tester.pump();
    expect(find.byType(AppLoadingState), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 60));
    await tester.pumpAndSettle();

    expect(find.byType(AppErrorState), findsOneWidget);
    expect(find.textContaining('Map timed out while loading'), findsOneWidget);
  });
}
