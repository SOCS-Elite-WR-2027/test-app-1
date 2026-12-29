import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/reminder.dart';
import '../models/saved_place.dart';

/// Persisted user preferences for theme, notifications, and location.
@immutable
class UserSettings {
  const UserSettings({
    this.themeMode = ThemeMode.system,
    this.notificationsEnabled = true,
    this.locationEnabled = true,
  });

  final ThemeMode themeMode;
  final bool notificationsEnabled;
  final bool locationEnabled;

  UserSettings copyWith({
    ThemeMode? themeMode,
    bool? notificationsEnabled,
    bool? locationEnabled,
  }) {
    return UserSettings(
      themeMode: themeMode ?? this.themeMode,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      locationEnabled: locationEnabled ?? this.locationEnabled,
    );
  }

  factory UserSettings.fromJson(Map<String, dynamic> json) {
    final modeName = json['themeMode'] as String?;
    return UserSettings(
      themeMode: ThemeMode.values.firstWhere(
        (m) => m.name == modeName,
        orElse: () => ThemeMode.system,
      ),
      notificationsEnabled: json['notificationsEnabled'] as bool? ?? true,
      locationEnabled: json['locationEnabled'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'themeMode': themeMode.name,
        'notificationsEnabled': notificationsEnabled,
        'locationEnabled': locationEnabled,
      };
}

/// Data persisted by [LocalStorage] as a single JSON document.
@immutable
class StoredState {
  const StoredState({
    this.bookmarks = const <String>{},
    this.bestScores = const <String, int>{},
    this.reminders = const <Reminder>[],
    this.savedPlaces = const <SavedPlace>[],
    this.customCategories = const <String>[],
    this.settings = const UserSettings(),
  });

  final Set<String> bookmarks;
  final Map<String, int> bestScores;
  final List<Reminder> reminders;
  final List<SavedPlace> savedPlaces;
  final List<String> customCategories;
  final UserSettings settings;
}

/// Saves and loads AwareVA state as JSON in [SharedPreferences].
///
/// All operations catch storage and decoding errors and fall back to safe
/// defaults so the app keeps working offline.
class LocalStorage {
  const LocalStorage({this.key = defaultKey});

  static const String defaultKey = 'awareva.state.v1';

  final String key;

  /// Reads the saved state. Returns an empty [StoredState] when nothing is
  /// stored or when the stored JSON is missing, corrupt or unreadable.
  Future<StoredState> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(key);
      if (raw == null || raw.isEmpty) {
        return const StoredState();
      }

      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        debugPrint('LocalStorage: ignoring non-object JSON payload.');
        return const StoredState();
      }

      final bookmarks = <String>{};
      final rawBookmarks = decoded['bookmarks'];
      if (rawBookmarks is List) {
        for (final entry in rawBookmarks) {
          if (entry is String && entry.isNotEmpty) {
            bookmarks.add(entry);
          }
        }
      }

      final bestScores = <String, int>{};
      final rawScores = decoded['bestScores'];
      if (rawScores is Map) {
        rawScores.forEach((topicId, score) {
          if (topicId is String && score is num) {
            bestScores[topicId] = score.toInt();
          }
        });
      }

      final reminders = <Reminder>[];
      final rawReminders = decoded['reminders'];
      if (rawReminders is List) {
        for (final entry in rawReminders) {
          if (entry is Map) {
            final reminder = Reminder.fromJson(
              Map<String, dynamic>.from(entry),
            );
            if (reminder.id.isNotEmpty && reminder.title.isNotEmpty) {
              reminders.add(reminder);
            }
          }
        }
      }

      final savedPlaces = <SavedPlace>[];
      final rawPlaces = decoded['savedPlaces'];
      if (rawPlaces is List) {
        for (final entry in rawPlaces) {
          if (entry is Map) {
            final place = SavedPlace.fromJson(
              Map<String, dynamic>.from(entry),
            );
            if (place.id.isNotEmpty && place.name.isNotEmpty) {
              savedPlaces.add(place);
            }
          }
        }
      }

      final customCategories = <String>[];
      final rawCategories = decoded['customCategories'];
      if (rawCategories is List) {
        for (final entry in rawCategories) {
          if (entry is String && entry.trim().isNotEmpty) {
            customCategories.add(entry.trim());
          }
        }
      }

      final rawSettings = decoded['settings'];
      final settings = rawSettings is Map
          ? UserSettings.fromJson(Map<String, dynamic>.from(rawSettings))
          : const UserSettings();

      return StoredState(
        bookmarks: bookmarks,
        bestScores: bestScores,
        reminders: reminders,
        savedPlaces: savedPlaces,
        customCategories: customCategories,
        settings: settings,
      );
    } catch (error, stackTrace) {
      debugPrint('LocalStorage: failed to load state: $error');
      debugPrintStack(stackTrace: stackTrace);
      return const StoredState();
    }
  }

  /// Writes [bookmarks], [bestScores], [reminders], and [savedPlaces] as JSON.
  ///
  /// Returns `true` on success and `false` when the write fails.
  Future<bool> save({
    required Set<String> bookmarks,
    required Map<String, int> bestScores,
    List<Reminder> reminders = const <Reminder>[],
    List<SavedPlace> savedPlaces = const <SavedPlace>[],
    List<String> customCategories = const <String>[],
    UserSettings settings = const UserSettings(),
  }) async {
    try {
      final payload = jsonEncode({
        'bookmarks': bookmarks.toList()..sort(),
        'bestScores': bestScores,
        'reminders': reminders.map((r) => r.toJson()).toList(),
        'savedPlaces': savedPlaces.map((p) => p.toJson()).toList(),
        'customCategories': customCategories,
        'settings': settings.toJson(),
      });
      final prefs = await SharedPreferences.getInstance();
      return await prefs.setString(key, payload);
    } catch (error, stackTrace) {
      debugPrint('LocalStorage: failed to save state: $error');
      debugPrintStack(stackTrace: stackTrace);
      return false;
    }
  }

  /// Removes the saved state.
  Future<bool> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return await prefs.remove(key);
    } catch (error) {
      debugPrint('LocalStorage: failed to clear state: $error');
      return false;
    }
  }
}
