import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:awareva_app/screens/map_screen.dart';
import 'package:awareva_app/screens/saved_places_screen.dart';
import 'package:awareva_app/services/location_service.dart';
import 'package:awareva_app/services/places_service.dart';
import 'package:awareva_app/state/app_state.dart';
import 'package:awareva_app/theme/app_theme.dart';

class _StubLocationService implements LocationService {
  @override
  Future<DeviceLocation> getCurrentLocation() async =>
      const DeviceLocation(latitude: 13.0800, longitude: 80.2700);

  @override
  Future<bool> openLocationSettings() async => true;

  @override
  Future<bool> openAppSettings() async => true;
}

class _FakePlacesService implements PlacesService {
  @override
  Future<List<PlaceSuggestion>> autocomplete(
    String query, {
    double? latitude,
    double? longitude,
  }) async =>
      const <PlaceSuggestion>[];

  @override
  Future<PlaceDetails> getPlaceDetails(String placeId) async =>
      throw UnimplementedError();

  @override
  Future<String> reverseGeocode(double latitude, double longitude) async =>
      '221B Baker Street';
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets(
    'Move map marker, review address & radius, save, list, edit, and delete place',
    (tester) async {
      final appState = AppState();
      await appState.load();

      var notifiedReady = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MapScreen(
            appState: appState,
            hasApiKey: true,
            locationService: _StubLocationService(),
            placesService: _FakePlacesService(),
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
              return Center(
                child: ElevatedButton(
                  key: const Key('simulate-marker-move'),
                  onPressed: () =>
                      onMarkerMoved?.call(const LatLng(51.5237, -0.1585)),
                  child: Text('Move Pin (${markers.length})'),
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Move map marker -> reverse-geocodes real address and shows coordinates.
      await tester.tap(find.byKey(const Key('simulate-marker-move')));
      await tester.pumpAndSettle();

      expect(find.text('Pinned Location'), findsOneWidget);
      expect(find.text('221B Baker Street'), findsOneWidget);
      expect(find.text('51.5237, -0.1585'), findsOneWidget);

      // 2. Open Save Place sheet, verify address/coordinates, adjust radius, and save.
      await tester.tap(find.widgetWithText(TextButton, 'Save place'));
      await tester.pumpAndSettle();

      expect(find.text('221B Baker Street'), findsWidgets);
      expect(find.text('51.52370, -0.15850'), findsOneWidget);
      expect(find.text('250 m'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Place name'),
        'Detective Office',
      );
      await tester.drag(find.byType(Slider), const Offset(120, 0));
      await tester.pumpAndSettle();

      final sheetSaveButton = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.widgetWithText(TextButton, 'Save place'),
      );
      await tester.ensureVisible(sheetSaveButton);
      await tester.tap(sheetSaveButton);
      await tester.pumpAndSettle();

      expect(appState.savedPlaces, hasLength(1));
      final saved = appState.savedPlaces.first;
      expect(saved.name, 'Detective Office');
      expect(saved.address, '221B Baker Street');
      expect(saved.radiusMeters, greaterThan(250));

      // Verify persistence in fresh AppState.
      final reloaded = AppState();
      await reloaded.load();
      expect(reloaded.savedPlaces, hasLength(1));
      expect(reloaded.savedPlaces.first.name, 'Detective Office');

      // 3. Open SavedPlacesScreen, list, edit, and delete.
      await tester.tap(find.byTooltip('Saved places'));
      await tester.pumpAndSettle();

      expect(find.byType(SavedPlacesScreen), findsOneWidget);
      expect(find.text('Detective Office'), findsOneWidget);
      expect(find.text('221B Baker Street'), findsOneWidget);

      // Edit place.
      await tester.tap(find.byTooltip('Edit place'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Place name'),
        'Baker St HQ',
      );
      await tester.ensureVisible(
        find.widgetWithText(TextButton, 'Update place'),
      );
      await tester.tap(find.widgetWithText(TextButton, 'Update place'));
      await tester.pumpAndSettle();

      expect(find.text('Baker St HQ'), findsOneWidget);
      expect(appState.savedPlaces.first.name, 'Baker St HQ');

      // Delete place.
      await tester.tap(find.byTooltip('Delete place'));
      await tester.pumpAndSettle();

      expect(find.text('Delete saved place?'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Delete'));
      await tester.pumpAndSettle();

      expect(find.text('No saved places yet'), findsOneWidget);
      expect(appState.savedPlaces, isEmpty);

      final afterDelete = AppState();
      await afterDelete.load();
      expect(afterDelete.savedPlaces, isEmpty);
    },
  );
}
