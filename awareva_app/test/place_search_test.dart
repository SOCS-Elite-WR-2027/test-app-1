import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:awareva_app/screens/map_screen.dart';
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
  List<PlaceSuggestion> nextSuggestions = const <PlaceSuggestion>[];
  PlaceDetails? nextDetails;
  PlacesException? nextError;

  @override
  Future<List<PlaceSuggestion>> autocomplete(
    String query, {
    double? latitude,
    double? longitude,
  }) async {
    if (nextError != null) {
      throw nextError!;
    }
    return nextSuggestions;
  }

  @override
  Future<PlaceDetails> getPlaceDetails(String placeId) async {
    if (nextError != null) {
      throw nextError!;
    }
    return nextDetails!;
  }

  @override
  Future<String> reverseGeocode(double latitude, double longitude) async =>
      '42 Oak Ave';
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('GooglePlacesService parses autocomplete, details, and API errors', () async {
    final mockClient = MockClient((request) async {
      if (request.url.path.contains('autocomplete')) {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'suggestions': [
              {
                'placePrediction': {
                  'placeId': 'ChIJ_123',
                  'structuredFormat': {
                    'mainText': {'text': 'Central Library'},
                    'secondaryText': {'text': 'Main Street'},
                  },
                },
              },
            ],
          }),
          200,
        );
      }
      if (request.url.path.endsWith('/ChIJ_123')) {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'id': 'ChIJ_123',
            'displayName': {'text': 'Central Library'},
            'formattedAddress': '100 Main Street',
            'location': {'latitude': 13.0900, 'longitude': 80.2800},
            'attributions': [
              {'provider': 'City Geo'},
            ],
          }),
          200,
        );
      }
      return http.Response(
        jsonEncode(<String, dynamic>{
          'error': {'message': 'API key not valid.'},
        }),
        403,
      );
    });

    final service = GooglePlacesService(apiKey: 'test-key', client: mockClient);

    final suggestions = await service.autocomplete('Library');
    expect(suggestions, hasLength(1));
    expect(suggestions.first.primaryText, 'Central Library');
    expect(suggestions.first.secondaryText, 'Main Street');

    final details = await service.getPlaceDetails('ChIJ_123');
    expect(details.name, 'Central Library');
    expect(details.formattedAddress, '100 Main Street');
    expect(details.latitude, 13.0900);
    expect(details.longitude, 80.2800);
    expect(details.attributions, ['City Geo']);

    await expectLater(
      service.getPlaceDetails('bad-id'),
      throwsA(
        isA<PlacesException>().having(
          (e) => e.message,
          'message',
          'API key not valid.',
        ),
      ),
    );

    final unconfigured = GooglePlacesService(apiKey: '', client: mockClient);
    await expectLater(
      unconfigured.autocomplete('Library'),
      throwsA(isA<PlacesException>()),
    );
  });

  testWidgets(
    'MapScreen shows suggestions, moves map to selected place, and handles no-results & API errors',
    (tester) async {
      final appState = AppState();
      await appState.load();

      final placesService = _FakePlacesService()
        ..nextSuggestions = const [
          PlaceSuggestion(
            placeId: 'p1',
            primaryText: 'City Pharmacy',
            secondaryText: '42 Oak Ave',
          ),
        ]
        ..nextDetails = const PlaceDetails(
          placeId: 'p1',
          name: 'City Pharmacy',
          formattedAddress: '42 Oak Ave',
          latitude: 13.1000,
          longitude: 80.2900,
          attributions: ['Maps Partner'],
        );

      var notifiedReady = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MapScreen(
            appState: appState,
            hasApiKey: true,
            locationService: _StubLocationService(),
            placesService: placesService,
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
                  'Camera: ${initialCameraPosition.target.latitude.toStringAsFixed(4)},'
                  '${initialCameraPosition.target.longitude.toStringAsFixed(4)} '
                  'Pins: ${markers.length}',
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Search and view suggestions + Powered by Google attribution.
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Search places, addresses…'),
        'City Pharmacy',
      );
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      expect(find.text('City Pharmacy'), findsWidgets);
      expect(find.text('42 Oak Ave'), findsOneWidget);
      expect(find.text('Powered by Google'), findsOneWidget);

      // 2. Select suggestion -> moves map camera and shows Place Details card.
      await tester.tap(find.widgetWithText(ListTile, 'City Pharmacy'));
      await tester.pumpAndSettle();

      expect(find.text('Camera: 13.1000,80.2900 Pins: 2'), findsOneWidget);
      expect(find.text('42 Oak Ave'), findsOneWidget);
      expect(find.text('13.1000, 80.2900'), findsOneWidget);
      expect(find.text('Maps Partner · Powered by Google'), findsOneWidget);

      // 3. No results state.
      placesService.nextSuggestions = const <PlaceSuggestion>[];
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Search places, addresses…'),
        'Nonexistent Place XYZ',
      );
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      expect(find.text('No places found for your search.'), findsOneWidget);

      // 4. API error state.
      placesService.nextError = const PlacesException(
        'Google Places API request was denied (403).',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Search places, addresses…'),
        'Cafe',
      );
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      expect(
        find.text('Google Places API request was denied (403).'),
        findsOneWidget,
      );
    },
  );
}
