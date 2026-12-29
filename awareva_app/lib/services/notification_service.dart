import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/reminder.dart';

/// Contract for scheduling, showing, canceling, and handling taps on local
/// reminder notifications.
abstract class NotificationService {
  /// Emits the `reminderId` whenever the user taps a notification while the
  /// app is in the foreground or background.
  Stream<String> get notificationTaps;

  /// Initializes notification channels, requests permissions, and returns any
  /// `reminderId` that launched the app from a closed state.
  Future<String?> initialize();

  /// Schedules (or cancels, if completed/past) a time-based notification for
  /// [reminder].
  Future<void> syncTimeReminder(Reminder reminder);

  /// Shows an immediate notification when a location [reminder] is triggered,
  /// deduplicating repeated triggers within the cooldown window.
  Future<void> showLocationTriggered(Reminder reminder);

  /// Cancels any pending or displayed notifications for [reminderId].
  Future<void> cancelForReminder(String reminderId);

  Future<void> dispose();
}

/// Android/cross-platform [NotificationService] backed by
/// [FlutterLocalNotificationsPlugin] with deduplication and cold-start tap
/// recovery.
class LocalNotificationService implements NotificationService {
  LocalNotificationService({
    FlutterLocalNotificationsPlugin? plugin,
    MethodChannel? nativeChannel,
    this.dedupeWindow = const Duration(minutes: 2),
  })  : _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
        _nativeChannel = nativeChannel ??
            const MethodChannel('com.example.awareva_app/geofencing');

  static const String timeChannelId = 'awareva_time_reminders';
  static const String locationChannelId = 'awareva_location_reminders';

  final FlutterLocalNotificationsPlugin _plugin;
  final MethodChannel _nativeChannel;
  final Duration dedupeWindow;

  final StreamController<String> _tapController =
      StreamController<String>.broadcast();
  final Map<String, DateTime> _recentAlerts = <String, DateTime>{};

  bool _initialized = false;

  bool get _isTestBinding => WidgetsBinding.instance.runtimeType
      .toString()
      .contains('TestWidgetsFlutterBinding');

  @override
  Stream<String> get notificationTaps => _tapController.stream;

  /// Deterministic non-negative 31-bit notification id per reminder + kind.
  static int notificationIdFor(String reminderId, {required bool isLocation}) {
    final raw = '${isLocation ? 'loc' : 'time'}:$reminderId'.hashCode;
    return raw & 0x7FFFFFFF;
  }

  @override
  Future<String?> initialize() async {
    if (_initialized) {
      return null;
    }
    _initialized = true;

    if (_isTestBinding) {
      return null;
    }

    tz_data.initializeTimeZones();

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidInit);

    await _plugin.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: (response) {
        final payload = response.payload;
        if (payload != null && payload.isNotEmpty) {
          _tapController.add(payload);
        }
      },
    );

    final androidImpl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (androidImpl != null) {
      await androidImpl.createNotificationChannel(
        const AndroidNotificationChannel(
          timeChannelId,
          'Scheduled Reminders',
          description: 'Time-based reminder alerts.',
          importance: Importance.high,
        ),
      );
      await androidImpl.createNotificationChannel(
        const AndroidNotificationChannel(
          locationChannelId,
          'Location Reminders',
          description: 'Alerts when arriving at or departing a saved place.',
          importance: Importance.high,
        ),
      );
      await androidImpl.requestNotificationsPermission();
    }

    final launchDetails = await _plugin.getNotificationAppLaunchDetails();
    final pluginPayload = launchDetails?.didNotificationLaunchApp == true
        ? launchDetails?.notificationResponse?.payload
        : null;
    if (pluginPayload != null && pluginPayload.isNotEmpty) {
      return pluginPayload;
    }

    try {
      final nativeId = await _nativeChannel
          .invokeMethod<String>('consumeLaunchReminderId');
      if (nativeId != null && nativeId.isNotEmpty) {
        return nativeId;
      }
    } on MissingPluginException {
      // Ignore on non-Android platforms.
    }

    return null;
  }

  @override
  Future<void> syncTimeReminder(Reminder reminder) async {
    final id = notificationIdFor(reminder.id, isLocation: false);
    if (_isTestBinding) {
      return;
    }

    await _plugin.cancel(id: id);

    if (reminder.isCompleted || reminder.isPaused) {
      return;
    }

    final nextOccurrence = reminder.nextOccurrenceAfter(DateTime.now());
    if (nextOccurrence == null) {
      return;
    }

    final scheduled = tz.TZDateTime(
      tz.local,
      nextOccurrence.year,
      nextOccurrence.month,
      nextOccurrence.day,
      nextOccurrence.hour,
      nextOccurrence.minute,
    );

    final DateTimeComponents? matchComponents;
    switch (reminder.recurrence) {
      case RecurrenceRule.daily:
        matchComponents = DateTimeComponents.time;
      case RecurrenceRule.weekly:
        matchComponents = DateTimeComponents.dayOfWeekAndTime;
      case RecurrenceRule.monthly:
        matchComponents = DateTimeComponents.dayOfMonthAndTime;
      case RecurrenceRule.oneTime:
      case RecurrenceRule.custom:
        matchComponents = null;
    }

    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        timeChannelId,
        'Scheduled Reminders',
        channelDescription: 'Time-based reminder alerts.',
        importance: Importance.high,
        priority: Priority.high,
      ),
    );
    final body = reminder.locationName.isNotEmpty
        ? 'Due now · ${reminder.locationName}'
        : 'Reminder due now';

    try {
      await _plugin.zonedSchedule(
        id: id,
        title: reminder.title,
        body: body,
        scheduledDate: scheduled,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        matchDateTimeComponents: matchComponents,
        payload: reminder.id,
      );
    } on PlatformException {
      // Android 12+ may restrict exact alarms; fall back to inexact scheduling.
      await _plugin.zonedSchedule(
        id: id,
        title: reminder.title,
        body: body,
        scheduledDate: scheduled,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: matchComponents,
        payload: reminder.id,
      );
    }
  }

  @override
  Future<void> showLocationTriggered(Reminder reminder) async {
    if (reminder.isCompleted || reminder.isPaused) {
      return;
    }

    final key = '${reminder.id}:${reminder.trigger.name}';
    final now = DateTime.now();
    final last = _recentAlerts[key];
    if (last != null && now.difference(last) < dedupeWindow) {
      return;
    }
    _recentAlerts[key] = now;

    if (_isTestBinding) {
      return;
    }

    final id = notificationIdFor(reminder.id, isLocation: true);
    final verb =
        reminder.trigger == GeofenceTrigger.depart ? 'Departed' : 'Arrived at';
    final body = reminder.locationName.isNotEmpty
        ? '$verb ${reminder.locationName}'
        : 'Location reminder triggered';

    await _plugin.show(
      id: id,
      title: reminder.title,
      body: body,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          locationChannelId,
          'Location Reminders',
          channelDescription:
              'Alerts when arriving at or departing a saved place.',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      payload: reminder.id,
    );
  }

  @override
  Future<void> cancelForReminder(String reminderId) async {
    _recentAlerts.removeWhere((key, _) => key.startsWith('$reminderId:'));
    if (_isTestBinding) {
      return;
    }
    await _plugin.cancel(id: notificationIdFor(reminderId, isLocation: false));
    await _plugin.cancel(id: notificationIdFor(reminderId, isLocation: true));
  }

  @override
  Future<void> dispose() async {
    await _tapController.close();
  }
}
