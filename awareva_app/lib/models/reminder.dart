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

/// Category grouping for a [Reminder].
enum ReminderCategory {
  general('General'),
  errands('Errands'),
  work('Work'),
  health('Health'),
  personal('Personal');

  const ReminderCategory(this.label);

  final String label;
}

/// Urgency level for a [Reminder].
enum ReminderPriority {
  low('Low'),
  medium('Medium'),
  high('High');

  const ReminderPriority(this.label);

  final String label;
}

/// A location-aware reminder persisted locally in [LocalStorage].
@immutable
class Reminder {
  const Reminder({
    required this.id,
    required this.title,
    this.locationName = '',
    this.latitude,
    this.longitude,
    this.notes = '',
    this.category = ReminderCategory.general,
    this.priority = ReminderPriority.medium,
    this.dueAt,
    this.isCompleted = false,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String locationName;
  final double? latitude;
  final double? longitude;
  final String notes;
  final ReminderCategory category;
  final ReminderPriority priority;
  final DateTime? dueAt;
  final bool isCompleted;
  final DateTime createdAt;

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
    double? latitude,
    double? longitude,
    String? notes,
    ReminderCategory? category,
    ReminderPriority? priority,
    DateTime? dueAt,
    bool clearDueAt = false,
    bool? isCompleted,
    DateTime? createdAt,
  }) {
    return Reminder(
      id: id ?? this.id,
      title: title ?? this.title,
      locationName: locationName ?? this.locationName,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      notes: notes ?? this.notes,
      category: category ?? this.category,
      priority: priority ?? this.priority,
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
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      notes: json['notes'] as String? ?? '',
      category: ReminderCategory.values.firstWhere(
        (c) => c.name == json['category'],
        orElse: () => ReminderCategory.general,
      ),
      priority: ReminderPriority.values.firstWhere(
        (p) => p.name == json['priority'],
        orElse: () => ReminderPriority.medium,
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
        'latitude': latitude,
        'longitude': longitude,
        'notes': notes,
        'category': category.name,
        'priority': priority.name,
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
