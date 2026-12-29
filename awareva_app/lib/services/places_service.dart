import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// An autocomplete place suggestion returned by Google Places API.
@immutable
class PlaceSuggestion {
  const PlaceSuggestion({
    required this.placeId,
    required this.primaryText,
    this.secondaryText = '',
  });

  final String placeId;
  final String primaryText;
  final String secondaryText;

  String get fullText =>
      secondaryText.isEmpty ? primaryText : '$primaryText, $secondaryText';
}

/// Detailed information about a selected place from Google Places API.
@immutable
class PlaceDetails {
  const PlaceDetails({
    required this.placeId,
    required this.name,
    required this.formattedAddress,
    required this.latitude,
    required this.longitude,
    this.attributions = const <String>[],
  });

  final String placeId;
  final String name;
  final String formattedAddress;
  final double latitude;
  final double longitude;
  final List<String> attributions;
}

/// User-facing error thrown when Google Places requests fail.
class PlacesException implements Exception {
  const PlacesException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Contract for place autocomplete, place details, and reverse geocoding.
abstract class PlacesService {
  Future<List<PlaceSuggestion>> autocomplete(
    String query, {
    double? latitude,
    double? longitude,
  });

  Future<PlaceDetails> getPlaceDetails(String placeId);

  Future<String> reverseGeocode(double latitude, double longitude);
}

/// Official Google Places API (New) v1 client.
class GooglePlacesService implements PlacesService {
  GooglePlacesService({
    String? apiKey,
    http.Client? client,
    this.timeout = const Duration(seconds: 10),
  })  : _apiKey = apiKey ?? const String.fromEnvironment('MAPS_API_KEY'),
        _client = client ?? http.Client();

  static const String _autocompleteUrl =
      'https://places.googleapis.com/v1/places:autocomplete';

  final String _apiKey;
  final http.Client _client;
  final Duration timeout;

  void _ensureApiKey() {
    if (_apiKey.trim().isEmpty) {
      throw const PlacesException(
        'Google Places API key is not configured. Pass --dart-define=MAPS_API_KEY=your_key to enable place search.',
      );
    }
  }

  @override
  Future<List<PlaceSuggestion>> autocomplete(
    String query, {
    double? latitude,
    double? longitude,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return const <PlaceSuggestion>[];
    }
    _ensureApiKey();

    final body = <String, dynamic>{
      'input': trimmed,
      if (latitude != null && longitude != null)
        'locationBias': <String, dynamic>{
          'circle': <String, dynamic>{
            'center': <String, dynamic>{
              'latitude': latitude,
              'longitude': longitude,
            },
            'radius': 25000.0,
          },
        },
    };

    final http.Response response;
    try {
      response = await _client
          .post(
            Uri.parse(_autocompleteUrl),
            headers: <String, String>{
              'Content-Type': 'application/json',
              'X-Goog-Api-Key': _apiKey,
            },
            body: jsonEncode(body),
          )
          .timeout(timeout);
    } on TimeoutException {
      throw const PlacesException(
        'Place search timed out. Check your connection and try again.',
      );
    } catch (_) {
      throw const PlacesException(
        'Network error while searching places. Check your connection.',
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw PlacesException(_extractErrorMessage(response.body, response.statusCode));
    }

    try {
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final rawSuggestions = decoded['suggestions'] as List? ?? const [];
      final results = <PlaceSuggestion>[];

      for (final item in rawSuggestions) {
        if (item is! Map) {
          continue;
        }
        final prediction = item['placePrediction'];
        if (prediction is! Map) {
          continue;
        }
        final placeId = prediction['placeId'] as String? ?? '';
        final structured = prediction['structuredFormat'] as Map?;
        final mainText =
            (structured?['mainText'] as Map?)?['text'] as String? ??
                (prediction['text'] as Map?)?['text'] as String? ??
                '';
        final secondaryText =
            (structured?['secondaryText'] as Map?)?['text'] as String? ?? '';

        if (placeId.isNotEmpty && mainText.isNotEmpty) {
          results.add(
            PlaceSuggestion(
              placeId: placeId,
              primaryText: mainText,
              secondaryText: secondaryText,
            ),
          );
        }
      }

      return results;
    } catch (_) {
      throw const PlacesException(
        'Received an unexpected response from Google Places.',
      );
    }
  }

  @override
  Future<PlaceDetails> getPlaceDetails(String placeId) async {
    _ensureApiKey();
    final encodedId = Uri.encodeComponent(placeId);
    final uri = Uri.parse('https://places.googleapis.com/v1/places/$encodedId');

    final http.Response response;
    try {
      response = await _client
          .get(
            uri,
            headers: <String, String>{
              'X-Goog-Api-Key': _apiKey,
              'X-Goog-FieldMask':
                  'id,displayName,formattedAddress,location,attributions',
            },
          )
          .timeout(timeout);
    } on TimeoutException {
      throw const PlacesException(
        'Timed out loading place details. Please try again.',
      );
    } catch (_) {
      throw const PlacesException(
        'Network error while loading place details.',
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw PlacesException(_extractErrorMessage(response.body, response.statusCode));
    }

    try {
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final displayName = decoded['displayName'] as Map?;
      final location = decoded['location'] as Map?;
      final lat = (location?['latitude'] as num?)?.toDouble();
      final lng = (location?['longitude'] as num?)?.toDouble();
      if (lat == null || lng == null) {
        throw const PlacesException(
          'Selected place does not have map coordinates.',
        );
      }

      final rawAttributions = decoded['attributions'] as List? ?? const [];
      final attributions = <String>[];
      for (final entry in rawAttributions) {
        if (entry is Map && entry['provider'] is String) {
          attributions.add(entry['provider'] as String);
        }
      }

      return PlaceDetails(
        placeId: decoded['id'] as String? ?? placeId,
        name: displayName?['text'] as String? ?? 'Selected place',
        formattedAddress: decoded['formattedAddress'] as String? ?? '',
        latitude: lat,
        longitude: lng,
        attributions: attributions,
      );
    } on PlacesException {
      rethrow;
    } catch (_) {
      throw const PlacesException(
        'Could not parse place details from Google Places.',
      );
    }
  }

  @override
  Future<String> reverseGeocode(double latitude, double longitude) async {
    _ensureApiKey();
    final uri = Uri.parse(
      'https://maps.googleapis.com/maps/api/geocode/json'
      '?latlng=$latitude,$longitude&key=${Uri.encodeQueryComponent(_apiKey)}',
    );

    final http.Response response;
    try {
      response = await _client.get(uri).timeout(timeout);
    } on TimeoutException {
      throw const PlacesException('Timed out looking up address.');
    } catch (_) {
      throw const PlacesException('Network error looking up address.');
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw PlacesException(_extractErrorMessage(response.body, response.statusCode));
    }

    try {
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final results = decoded['results'] as List? ?? const [];
      if (results.isEmpty) {
        return '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}';
      }
      final first = results.first as Map;
      return first['formatted_address'] as String? ??
          '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}';
    } catch (_) {
      throw const PlacesException('Could not parse address from Geocoding API.');
    }
  }

  String _extractErrorMessage(String body, int statusCode) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map && decoded['error'] is Map) {
        final msg = (decoded['error'] as Map)['message'];
        if (msg is String && msg.isNotEmpty) {
          return msg;
        }
      }
    } catch (_) {
      // Ignore malformed error body.
    }
    if (statusCode == 403 || statusCode == 401) {
      return 'Google Places API request was denied ($statusCode). Check your API key and enabled APIs.';
    }
    return 'Google Places request failed ($statusCode). Please try again.';
  }
}
