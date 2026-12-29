import 'package:flutter/foundation.dart';

/// Lifecycle status of a saved [Reminder].
enum ReminderStatus {
  upcoming('Upcoming'),
  pending('Pending'),
  overdue('Overdue'),
  completed('Completed');

  const ReminderStatus(this.label);

  final String label;
}

/// Built-in reminder category names.
abstract final class ReminderCategories {
  static const String shopping = 'Shopping';
  static const String college = 'College';
  static const String work = 'Work';
  static const String personal = 'Personal';

  static const List<String> defaults = <String>[
    shopping,
    college,
    work,
    personal,
  ];

  static String normalize(String? raw) {
    final trimmed = (raw ?? '').trim();
    if (trimmed.isEmpty) {
      return personal;
    }
    switch (trimmed.toLowerCase()) {
      case 'shopping':
      case 'errands':
        return shopping;
      case 'college':
        return college;
      case 'work':
        return work;
      case 'personal':
      case 'general':
      case 'health':
        return personal;
      default:
        return trimmed;
    }
  }
}

/// Urgency level for a [Reminder].
enum ReminderPriority {
  low('Low'),
  medium('Medium'),
  high('High');

  const ReminderPriority(this.label);

  final String label;
}

/// Geofence transition that triggers a location-based [Reminder].
enum GeofenceTrigger {
  arrive('On arrival'),
  depart('On departure');

  const GeofenceTrigger(this.label);

  final String label;
}

/// Repeat cadence for a [Reminder].
enum RecurrenceRule {
  oneTime('One-time'),
  daily('Daily'),
  weekly('Weekly'),
  monthly('Monthly'),
  custom('Custom');

  const RecurrenceRule(this.label);

  final String label;
}

/// A location-aware reminder persisted locally in [LocalStorage].
@immutable
class Reminder {
  const Reminder({
    required this.id,
    required this.title,
    this.locationName = '',
    this.savedPlaceId,
    this.latitude,
    this.longitude,
    this.trigger = GeofenceTrigger.arrive,
    this.radiusMeters,
    this.notes = '',
    this.category = ReminderCategories.personal,
    this.priority = ReminderPriority.medium,
    this.recurrence = RecurrenceRule.oneTime,
    this.customIntervalDays = 1,
    this.isPaused = false,
    this.ownerId = '',
    this.ownerEmail = '',
    this.sharedWithEmails = const <String>[],
    this.dueAt,
    this.isCompleted = false,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String locationName;
  final String? savedPlaceId;
  final double? latitude;
  final double? longitude;
  final GeofenceTrigger trigger;
  final double? radiusMeters;
  final String notes;
  final String category;
  final ReminderPriority priority;
  final RecurrenceRule recurrence;
  final int customIntervalDays;
  final bool isPaused;
  final String ownerId;
  final String ownerEmail;
  final List<String> sharedWithEmails;
  final DateTime? dueAt;
  final bool isCompleted;
  final DateTime createdAt;

  bool get isRecurring => recurrence != RecurrenceRule.oneTime;

  bool get hasLocationTrigger =>
      savedPlaceId != null &&
      savedPlaceId!.isNotEmpty &&
      latitude != null &&
      longitude != null;

  String get recurrenceSummary {
    if (recurrence == RecurrenceRule.oneTime) {
      return 'One-time';
    }
    final base = recurrence == RecurrenceRule.custom
        ? 'Every $customIntervalDays ${customIntervalDays == 1 ? 'day' : 'days'}'
        : recurrence.label;
    return isPaused ? '$base (Paused)' : base;
  }

  /// Computes the next local-time occurrence strictly after [reference] (or
  /// [dueAt] itself when [dueAt] is already in the future).
  ///
  /// Preserves local wall-clock hour/minute across DST/time-zone shifts and
  /// clamps month-end dates for monthly repeats.
  DateTime? nextOccurrenceAfter(DateTime reference) {
    final anchor = dueAt;
    if (anchor == null || isCompleted || isPaused) {
      return null;
    }
    if (anchor.isAfter(reference)) {
      return anchor;
    }
    if (recurrence == RecurrenceRule.oneTime) {
      return null;
    }

    var candidate = anchor;
    var guard = 0;
    while (!candidate.isAfter(reference) && guard < 1000) {
      guard++;
      switch (recurrence) {
        case RecurrenceRule.oneTime:
          return null;
        case RecurrenceRule.daily:
          candidate = DateTime(
            candidate.year,
            candidate.month,
            candidate.day + 1,
            anchor.hour,
            anchor.minute,
          );
        case RecurrenceRule.weekly:
          candidate = DateTime(
            candidate.year,
            candidate.month,
            candidate.day + 7,
            anchor.hour,
            anchor.minute,
          );
        case RecurrenceRule.monthly:
          final nextMonthStart = DateTime(candidate.year, candidate.month + 1, 1);
          final daysInTargetMonth =
              DateTime(nextMonthStart.year, nextMonthStart.month + 1, 0).day;
          final clampedDay =
              anchor.day > daysInTargetMonth ? daysInTargetMonth : anchor.day;
          candidate = DateTime(
            nextMonthStart.year,
            nextMonthStart.month,
            clampedDay,
            anchor.hour,
            anchor.minute,
          );
        case RecurrenceRule.custom:
          final step = customIntervalDays < 1 ? 1 : customIntervalDays;
          candidate = DateTime(
            candidate.year,
            candidate.month,
            candidate.day + step,
            anchor.hour,
            anchor.minute,
          );
      }
    }
    return candidate.isAfter(reference) ? candidate : null;
  }

  /// Computes the reminder's status relative to [referenceTime] (defaults to now).
  ReminderStatus statusAt([DateTime? referenceTime]) {
    if (isCompleted) {
      return ReminderStatus.completed;
    }
    final due = dueAt;
    if (due == null) {
      return ReminderStatus.pending;
    }
    final now = referenceTime ?? DateTime.now();
    if (due.isBefore(now)) {
      return ReminderStatus.overdue;
    }
    return ReminderStatus.upcoming;
  }

  Reminder copyWith({
    String? id,
    String? title,
    String? locationName,
    String? savedPlaceId,
    double? latitude,
    double? longitude,
    GeofenceTrigger? trigger,
    double? radiusMeters,
    bool clearLocation = false,
    String? notes,
    String? category,
    ReminderPriority? priority,
    RecurrenceRule? recurrence,
    int? customIntervalDays,
    bool? isPaused,
    String? ownerId,
    String? ownerEmail,
    List<String>? sharedWithEmails,
    DateTime? dueAt,
    bool clearDueAt = false,
    bool? isCompleted,
    DateTime? createdAt,
  }) {
    return Reminder(
      id: id ?? this.id,
      title: title ?? this.title,
      locationName: clearLocation ? '' : (locationName ?? this.locationName),
      savedPlaceId: clearLocation ? null : (savedPlaceId ?? this.savedPlaceId),
      latitude: clearLocation ? null : (latitude ?? this.latitude),
      longitude: clearLocation ? null : (longitude ?? this.longitude),
      trigger: trigger ?? this.trigger,
      radiusMeters: clearLocation ? null : (radiusMeters ?? this.radiusMeters),
      notes: notes ?? this.notes,
      category: category ?? this.category,
      priority: priority ?? this.priority,
      recurrence: recurrence ?? this.recurrence,
      customIntervalDays: customIntervalDays ?? this.customIntervalDays,
      isPaused: isPaused ?? this.isPaused,
      ownerId: ownerId ?? this.ownerId,
      ownerEmail: ownerEmail ?? this.ownerEmail,
      sharedWithEmails: sharedWithEmails ?? this.sharedWithEmails,
      dueAt: clearDueAt ? null : (dueAt ?? this.dueAt),
      isCompleted: isCompleted ?? this.isCompleted,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  factory Reminder.fromJson(Map<String, dynamic> json) {
    final dueRaw = json['dueAt'] as String?;
    final createdRaw = json['createdAt'] as String?;
    return Reminder(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      locationName: json['locationName'] as String? ?? '',
      savedPlaceId: json['savedPlaceId'] as String?,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      trigger: GeofenceTrigger.values.firstWhere(
        (t) => t.name == json['trigger'],
        orElse: () => GeofenceTrigger.arrive,
      ),
      radiusMeters: (json['radiusMeters'] as num?)?.toDouble(),
      notes: json['notes'] as String? ?? '',
      category: ReminderCategories.normalize(json['category'] as String?),
      priority: ReminderPriority.values.firstWhere(
        (p) => p.name == json['priority'],
        orElse: () => ReminderPriority.medium,
      ),
      recurrence: RecurrenceRule.values.firstWhere(
        (r) => r.name == json['recurrence'],
        orElse: () => RecurrenceRule.oneTime,
      ),
      customIntervalDays: (json['customIntervalDays'] as num?)?.toInt() ?? 1,
      isPaused: json['isPaused'] as bool? ?? false,
      ownerId: json['ownerId'] as String? ?? '',
      ownerEmail: json['ownerEmail'] as String? ?? '',
      sharedWithEmails: List<String>.from(
        json['sharedWithEmails'] as List? ?? const <String>[],
      ),
      dueAt: dueRaw != null ? DateTime.tryParse(dueRaw) : null,
      isCompleted: json['isCompleted'] as bool? ?? false,
      createdAt: (createdRaw != null ? DateTime.tryParse(createdRaw) : null) ??
          DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'title': title,
        'locationName': locationName,
        'savedPlaceId': savedPlaceId,
        'latitude': latitude,
        'longitude': longitude,
        'trigger': trigger.name,
        'radiusMeters': radiusMeters,
        'notes': notes,
        'category': category,
        'priority': priority.name,
        'recurrence': recurrence.name,
        'customIntervalDays': customIntervalDays,
        'isPaused': isPaused,
        'ownerId': ownerId,
        'ownerEmail': ownerEmail,
        'sharedWithEmails': sharedWithEmails,
        'dueAt': dueAt?.toIso8601String(),
        'isCompleted': isCompleted,
        'createdAt': createdAt.toIso8601String(),
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is Reminder && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
