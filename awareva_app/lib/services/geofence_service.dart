import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';

import '../models/reminder.dart';

/// Transition event emitted when the device enters or exits a registered geofence.
@immutable
class GeofenceEvent {
  const GeofenceEvent({
    required this.reminderId,
    required this.trigger,
    required this.timestamp,
  });

  final String reminderId;
  final GeofenceTrigger trigger;
  final DateTime timestamp;
}

/// Readiness status for background geofencing on the current device.
@immutable
class GeofenceReadiness {
  const GeofenceReadiness({
    required this.hasBackgroundPermission,
    required this.isIgnoringBatteryOptimizations,
  });

  final bool hasBackgroundPermission;
  final bool isIgnoringBatteryOptimizations;

  bool get isReady => hasBackgroundPermission && isIgnoringBatteryOptimizations;
}

/// Typed exception thrown when registering or removing a geofence fails.
class GeofenceException implements Exception {
  const GeofenceException(this.message, {this.isPermissionIssue = false});

  final String message;
  final bool isPermissionIssue;

  @override
  String toString() => message;
}

/// Platform geofencing contract for registering, removing, and listening to
/// arrival/departure transitions.
abstract class GeofenceService {
  Stream<GeofenceEvent> get events;
  Future<void> registerForReminder(Reminder reminder);
  Future<void> removeForReminder(String reminderId);
  Future<GeofenceReadiness> checkReadiness();
  Future<bool> requestBackgroundPermission();
  Future<void> openBatteryOptimizationSettings();
}

/// Native Android [GeofencingClient] integration via [MethodChannel] and
/// [EventChannel], with safe no-op handling on non-Android/test environments.
class AndroidGeofenceService implements GeofenceService {
  AndroidGeofenceService({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
  })  : _methodChannel = methodChannel ??
            const MethodChannel('com.example.awareva_app/geofencing'),
        _eventChannel = eventChannel ??
            const EventChannel('com.example.awareva_app/geofence_events');

  final MethodChannel _methodChannel;
  final EventChannel _eventChannel;
  Stream<GeofenceEvent>? _cachedEvents;

  bool get _isTestBinding => WidgetsBinding.instance.runtimeType
      .toString()
      .contains('TestWidgetsFlutterBinding');

  @override
  Stream<GeofenceEvent> get events {
    if (_isTestBinding) {
      return const Stream<GeofenceEvent>.empty();
    }
    _cachedEvents ??= _eventChannel.receiveBroadcastStream().map((dynamic raw) {
      final map = Map<String, dynamic>.from(raw as Map);
      final triggerName = map['transition'] as String? ?? 'arrive';
      final ms = map['timestamp'] as int?;
      return GeofenceEvent(
        reminderId: map['reminderId'] as String? ?? '',
        trigger: triggerName == 'depart'
            ? GeofenceTrigger.depart
            : GeofenceTrigger.arrive,
        timestamp: ms != null
            ? DateTime.fromMillisecondsSinceEpoch(ms)
            : DateTime.now(),
      );
    });
    return _cachedEvents!;
  }

  @override
  Future<void> registerForReminder(Reminder reminder) async {
    if (!reminder.hasLocationTrigger || reminder.isCompleted) {
      await removeForReminder(reminder.id);
      return;
    }
    if (_isTestBinding) {
      return;
    }

    try {
      await _methodChannel.invokeMethod<bool>('registerGeofence', <String, dynamic>{
        'id': reminder.id,
        'latitude': reminder.latitude,
        'longitude': reminder.longitude,
        'radiusMeters': (reminder.radiusMeters ?? 250).clamp(50, 5000).toDouble(),
        'trigger': reminder.trigger.name,
      });
    } on MissingPluginException {
      // Non-Android platforms do not expose the Android geofencing channel.
    } on PlatformException catch (e) {
      throw GeofenceException(
        e.message ?? 'Could not register geofence.',
        isPermissionIssue: e.code == 'PERMISSION_DENIED',
      );
    }
  }

  @override
  Future<void> removeForReminder(String reminderId) async {
    if (_isTestBinding) {
      return;
    }
    try {
      await _methodChannel.invokeMethod<bool>('removeGeofence', <String, dynamic>{
        'id': reminderId,
      });
    } on MissingPluginException {
      // Ignore on unsupported platforms.
    } on PlatformException catch (e) {
      throw GeofenceException(e.message ?? 'Could not remove geofence.');
    }
  }

  @override
  Future<GeofenceReadiness> checkReadiness() async {
    if (_isTestBinding) {
      return const GeofenceReadiness(
        hasBackgroundPermission: true,
        isIgnoringBatteryOptimizations: true,
      );
    }
    try {
      final hasPermission = await _methodChannel
              .invokeMethod<bool>('hasBackgroundPermission') ??
          false;
      final ignoringBattery = await _methodChannel
              .invokeMethod<bool>('isIgnoringBatteryOptimizations') ??
          true;
      return GeofenceReadiness(
        hasBackgroundPermission: hasPermission,
        isIgnoringBatteryOptimizations: ignoringBattery,
      );
    } on MissingPluginException {
      return const GeofenceReadiness(
        hasBackgroundPermission: true,
        isIgnoringBatteryOptimizations: true,
      );
    }
  }

  @override
  Future<bool> requestBackgroundPermission() async {
    if (_isTestBinding) {
      return true;
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return false;
    }
    if (permission == LocationPermission.whileInUse) {
      permission = await Geolocator.requestPermission();
    }
    return permission == LocationPermission.always;
  }

  @override
  Future<void> openBatteryOptimizationSettings() async {
    if (_isTestBinding) {
      return;
    }
    try {
      await _methodChannel.invokeMethod<bool>('openBatteryOptimizationSettings');
    } on MissingPluginException {
      // Ignore on unsupported platforms.
    }
  }
}
