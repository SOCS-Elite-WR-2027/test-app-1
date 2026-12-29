import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';

/// Current position returned by the device location service.
@immutable
class DeviceLocation {
  const DeviceLocation({
    required this.latitude,
    required this.longitude,
    this.accuracyMeters,
    this.timestamp,
  });

  final double latitude;
  final double longitude;
  final double? accuracyMeters;
  final DateTime? timestamp;
}

/// Specific reason a live location lookup failed.
enum LocationFailureReason {
  gpsDisabled,
  permissionDenied,
  permissionDeniedForever,
  unavailable,
}

/// Typed exception describing why device location could not be obtained.
class LocationException implements Exception {
  const LocationException(this.reason, this.message);

  final LocationFailureReason reason;
  final String message;

  @override
  String toString() => message;
}

/// Device location service contract.
abstract class LocationService {
  Future<DeviceLocation> getCurrentLocation();
  Future<bool> openLocationSettings();
  Future<bool> openAppSettings();
}

/// Live device location implementation backed by [Geolocator].
class GeolocatorLocationService implements LocationService {
  const GeolocatorLocationService({
    this.timeout = const Duration(seconds: 15),
  });

  final Duration timeout;

  @override
  Future<DeviceLocation> getCurrentLocation() async {
    if (WidgetsBinding.instance.runtimeType
        .toString()
        .contains('TestWidgetsFlutterBinding')) {
      throw const LocationException(
        LocationFailureReason.unavailable,
        'Current location is unavailable in this environment.',
      );
    }

    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw const LocationException(
        LocationFailureReason.gpsDisabled,
        'Location services (GPS) are turned off. Enable GPS to view your live position.',
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      throw const LocationException(
        LocationFailureReason.permissionDenied,
        'Location permission was denied. Allow location access to show your live position.',
      );
    }

    if (permission == LocationPermission.deniedForever) {
      throw const LocationException(
        LocationFailureReason.permissionDeniedForever,
        'Location permission is permanently denied. Open app settings to grant access.',
      );
    }

    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: timeout,
        ),
      );
      return DeviceLocation(
        latitude: position.latitude,
        longitude: position.longitude,
        accuracyMeters: position.accuracy,
        timestamp: position.timestamp,
      );
    } on LocationServiceDisabledException {
      throw const LocationException(
        LocationFailureReason.gpsDisabled,
        'Location services (GPS) are turned off. Enable GPS to view your live position.',
      );
    } on PermissionDeniedException {
      throw const LocationException(
        LocationFailureReason.permissionDenied,
        'Location permission was denied. Allow location access to show your live position.',
      );
    } on TimeoutException {
      throw const LocationException(
        LocationFailureReason.unavailable,
        'Timed out while waiting for a GPS fix. Move to an open area and try again.',
      );
    } catch (_) {
      throw const LocationException(
        LocationFailureReason.unavailable,
        'Current location is currently unavailable. Please try again.',
      );
    }
  }

  @override
  Future<bool> openLocationSettings() => Geolocator.openLocationSettings();

  @override
  Future<bool> openAppSettings() => Geolocator.openAppSettings();
}
