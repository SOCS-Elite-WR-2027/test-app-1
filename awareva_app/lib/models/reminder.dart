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

/// A location-aware reminder persisted locally in [LocalStorage].
@immutable
class Reminder {
  const Reminder({
    required this.id,
    required this.title,
    this.locationName = '',
    this.notes = '',
    this.dueAt,
    this.isCompleted = false,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String locationName;
  final String notes;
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
    String? notes,
    DateTime? dueAt,
    bool clearDueAt = false,
    bool? isCompleted,
    DateTime? createdAt,
  }) {
    return Reminder(
      id: id ?? this.id,
      title: title ?? this.title,
      locationName: locationName ?? this.locationName,
      notes: notes ?? this.notes,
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
      notes: json['notes'] as String? ?? '',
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
        'notes': notes,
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
