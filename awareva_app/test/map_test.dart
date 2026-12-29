import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:awareva_app/models/reminder.dart';
import 'package:awareva_app/screens/map_screen.dart';
import 'package:awareva_app/state/app_state.dart';
import 'package:awareva_app/theme/app_theme.dart';
import 'package:awareva_app/widgets/app_state_view.dart';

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

  testWidgets('Network failure shows error and recovers on retry', (
    tester,
  ) async {
    final appState = AppState();
    await appState.load();
    await appState.addReminder(
      Reminder(
        id: 'r1',
        title: 'Pick up package',
        locationName: 'Post Office',
        latitude: 37.78,
        longitude: -122.41,
        createdAt: DateTime(2026, 12, 29, 10, 0),
      ),
    );

    var online = false;
    var notifiedReady = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MapScreen(
          appState: appState,
          hasApiKey: true,
          isOnlineCheck: () async => online,
          mapViewBuilder: (
            context, {
            required initialCameraPosition,
            required markers,
            required mapType,
            required onMapReady,
          }) {
            if (!notifiedReady) {
              notifiedReady = true;
              WidgetsBinding.instance.addPostFrameCallback((_) => onMapReady());
            }
            return Container(
              key: const Key('test-google-map'),
              child: Text('Markers: ${markers.length} (${mapType.name})'),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AppErrorState), findsOneWidget);
    expect(
      find.textContaining('No internet connection'),
      findsOneWidget,
    );

    // Recover network and tap Try again.
    online = true;
    notifiedReady = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('test-google-map')), findsOneWidget);
    expect(find.text('Markers: 1 (normal)'), findsOneWidget);
    expect(find.text('1 pinned reminder locations'), findsOneWidget);
    expect(find.text('1 pins'), findsOneWidget);

    // Toggle map type.
    await tester.tap(find.byTooltip('Toggle map type'));
    await tester.pumpAndSettle();
    expect(find.text('Markers: 1 (hybrid)'), findsOneWidget);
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
          mapLoadTimeout: const Duration(milliseconds: 50),
          mapViewBuilder: (
            context, {
            required initialCameraPosition,
            required markers,
            required mapType,
            required onMapReady,
          }) {
            // Never calls onMapReady to simulate tile/load hang.
            return const SizedBox.expand();
          },
        ),
      ),
    );

    expect(find.byType(AppLoadingState), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 60));
    await tester.pumpAndSettle();

    expect(find.byType(AppErrorState), findsOneWidget);
    expect(find.textContaining('Map timed out while loading'), findsOneWidget);
  });
}
