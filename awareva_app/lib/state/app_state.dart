import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;

import '../models/reminder.dart';
import '../models/saved_place.dart';
import '../services/geofence_service.dart';
import '../services/local_storage.dart';
import '../services/notification_service.dart';

/// App-wide state for bookmarked topics, best quiz scores, reminders, and
/// saved places.
///
/// Persists changes locally as JSON with [LocalStorage] and syncs active
/// location triggers with [GeofenceService] and [NotificationService].
class AppState extends ChangeNotifier {
  AppState({
    LocalStorage? storage,
    GeofenceService? geofenceService,
    NotificationService? notificationService,
  })  : _storage = storage ?? const LocalStorage(),
        _geofenceService = geofenceService ?? AndroidGeofenceService(),
        _notificationService =
            notificationService ?? LocalNotificationService();

  final LocalStorage _storage;
  final GeofenceService _geofenceService;
  final NotificationService _notificationService;
  StreamSubscription<GeofenceEvent>? _geofenceSubscription;
  StreamSubscription<String>? _notificationTapSubscription;

  final Set<String> _bookmarks = <String>{};
  final Map<String, int> _bestScores = <String, int>{};
  final List<Reminder> _reminders = <Reminder>[];
  final List<SavedPlace> _savedPlaces = <SavedPlace>[];
  final List<String> _customCategories = <String>[];
  UserSettings _settings = const UserSettings();

  bool _loaded = false;
  bool _isLoading = false;
  bool _disposed = false;
  String? _loadError;
  String? _lastSaveError;
  String? _geofenceWarning;
  GeofenceEvent? _lastTriggeredEvent;
  String? _pendingNotificationReminderId;

  /// Whether persisted data has been loaded from disk.
  bool get isLoaded => _loaded;

  /// Whether [load] is currently running.
  bool get isLoading => _isLoading;

  /// Error message if the last [load] failed, or `null` when healthy.
  String? get loadError => _loadError;

  /// A message describing the last failed save, or `null` when saves succeed.
  String? get lastSaveError => _lastSaveError;

  /// Warning shown when geofence registration needs background permission.
  String? get geofenceWarning => _geofenceWarning;

  /// Most recent arrival/departure transition emitted by [GeofenceService].
  GeofenceEvent? get lastTriggeredEvent => _lastTriggeredEvent;

  /// Exposed for UI readiness checks (background permission / battery settings).
  GeofenceService get geofenceService => _geofenceService;

  /// Reminder id from a tapped notification waiting to be opened.
  String? get pendingNotificationReminderId => _pendingNotificationReminderId;

  /// Consumes and clears [pendingNotificationReminderId] once navigated.
  String? consumePendingNotificationReminderId() {
    final id = _pendingNotificationReminderId;
    _pendingNotificationReminderId = null;
    return id;
  }

  /// Ids of all bookmarked topics.
  Set<String> get bookmarks => Set.unmodifiable(_bookmarks);

  /// Best score per topic id.
  Map<String, int> get bestScores => Map.unmodifiable(_bestScores);

  /// All saved reminders.
  List<Reminder> get reminders => List.unmodifiable(_reminders);

  /// All saved places with reminder radii.
  List<SavedPlace> get savedPlaces => List.unmodifiable(_savedPlaces);

  /// User-defined custom reminder categories.
  List<String> get customCategories => List.unmodifiable(_customCategories);

  /// Persisted user preferences (theme, notifications, location).
  UserSettings get settings => _settings;

  /// Combined built-in and custom reminder categories.
  List<String> get allCategories {
    final seen = <String>{...ReminderCategories.defaults};
    for (final c in _customCategories) {
      seen.add(c);
    }
    for (final r in _reminders) {
      if (r.category.isNotEmpty) {
        seen.add(r.category);
      }
    }
    return seen.toList(growable: false);
  }

  /// Reminders filtered by [status] at [referenceTime].
  List<Reminder> remindersByStatus(
    ReminderStatus status, {
    DateTime? referenceTime,
  }) {
    return _reminders
        .where((r) => r.statusAt(referenceTime) == status)
        .toList(growable: false);
  }

  /// Loads bookmarks and best scores from local storage.
  ///
  /// Guards against concurrent or post-dispose calls and records any
  /// unexpected error in [loadError].
  Future<void> load() async {
    if (_isLoading || _disposed) {
      return;
    }

    _isLoading = true;
    _loadError = null;
    notifyListeners();

    try {
      final stored = await _storage.load();
      if (_disposed) {
        return;
      }

      _bookmarks
        ..clear()
        ..addAll(stored.bookmarks);
      _bestScores
        ..clear()
        ..addAll(stored.bestScores);
      _reminders
        ..clear()
        ..addAll(stored.reminders);
      _savedPlaces
        ..clear()
        ..addAll(stored.savedPlaces);
      _customCategories
        ..clear()
        ..addAll(stored.customCategories);
      _settings = stored.settings;

      final launchReminderId = await _notificationService.initialize();
      if (launchReminderId != null && launchReminderId.isNotEmpty) {
        _pendingNotificationReminderId = launchReminderId;
      }
      _notificationTapSubscription ??=
          _notificationService.notificationTaps.listen(_handleNotificationTap);

      _geofenceSubscription ??=
          _geofenceService.events.listen(_handleGeofenceEvent);
      for (final reminder in _reminders) {
        if (reminder.hasLocationTrigger && !reminder.isCompleted) {
          await _syncGeofence(reminder);
        }
        await _notificationService.syncTimeReminder(reminder);
      }

      _loaded = true;
    } catch (error) {
      if (_disposed) {
        return;
      }
      _loadError = 'Could not load your saved progress.';
      debugPrint('AppState: failed to load state: $error');
    } finally {
      _isLoading = false;
      if (!_disposed) {
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _geofenceSubscription?.cancel();
    _notificationTapSubscription?.cancel();
    _notificationService.dispose();
    super.dispose();
  }

  /// Whether the topic with [topicId] is bookmarked.
  bool isBookmarked(String topicId) => _bookmarks.contains(topicId);

  /// Adds or removes [topicId] from bookmarks and persists the change.
  Future<void> toggleBookmark(String topicId) async {
    if (!_bookmarks.remove(topicId)) {
      _bookmarks.add(topicId);
    }
    notifyListeners();
    await _persist();
  }

  /// Best score for [topicId], or 0 if the quiz has not been attempted.
  int getBestScore(String topicId) => _bestScores[topicId] ?? 0;

  /// Stores [score] for [topicId] if it beats the current best score.
  ///
  /// Returns `true` when a new best score was recorded.
  Future<bool> setBestScore(String topicId, int score) async {
    final current = getBestScore(topicId);
    if (score <= current) {
      return false;
    }

    _bestScores[topicId] = score;
    notifyListeners();
    await _persist();
    return true;
  }

  void _handleNotificationTap(String reminderId) {
    if (_disposed || reminderId.isEmpty) {
      return;
    }
    _pendingNotificationReminderId = reminderId;
    notifyListeners();
  }

  void _handleGeofenceEvent(GeofenceEvent event) {
    if (_disposed) {
      return;
    }
    _lastTriggeredEvent = event;
    final matches = _reminders
        .where((r) => r.id == event.reminderId && !r.isCompleted)
        .toList(growable: false);
    if (matches.isNotEmpty) {
      _notificationService.showLocationTriggered(matches.first);
    }
    notifyListeners();
  }

  Future<void> _syncGeofence(Reminder reminder) async {
    try {
      await _geofenceService.registerForReminder(reminder);
      if (!_disposed && _geofenceWarning != null) {
        _geofenceWarning = null;
        notifyListeners();
      }
    } on GeofenceException catch (e) {
      if (!_disposed) {
        _geofenceWarning = e.message;
        notifyListeners();
      }
    }
  }

  Future<void> _removeGeofence(String reminderId) async {
    try {
      await _geofenceService.removeForReminder(reminderId);
    } on GeofenceException catch (e) {
      if (!_disposed) {
        _geofenceWarning = e.message;
        notifyListeners();
      }
    }
  }

  /// Registers a custom reminder category and persists it locally.
  Future<void> addCustomCategory(String category) async {
    final trimmed = category.trim();
    if (trimmed.isEmpty) {
      return;
    }
    final exists = allCategories.any(
      (c) => c.toLowerCase() == trimmed.toLowerCase(),
    );
    if (exists) {
      return;
    }
    _customCategories.add(trimmed);
    notifyListeners();
    await _persist();
  }

  /// Adds a new reminder, persists it locally, and registers any geofence.
  Future<void> addReminder(Reminder reminder) async {
    if (reminder.category.isNotEmpty &&
        !allCategories.any(
          (c) => c.toLowerCase() == reminder.category.toLowerCase(),
        )) {
      _customCategories.add(reminder.category);
    }
    _reminders.insert(0, reminder);
    notifyListeners();
    await _persist();
    await _syncGeofence(reminder);
    await _notificationService.syncTimeReminder(reminder);
  }

  /// Updates an existing reminder by id, persists it, and syncs geofence.
  Future<void> updateReminder(Reminder updated) async {
    final index = _reminders.indexWhere((r) => r.id == updated.id);
    if (index == -1) {
      return;
    }
    _reminders[index] = updated;
    notifyListeners();
    await _persist();
    await _syncGeofence(updated);
    await _notificationService.syncTimeReminder(updated);
  }

  /// Toggles completion state for the reminder with [reminderId].
  Future<void> toggleReminderCompleted(String reminderId) async {
    final index = _reminders.indexWhere((r) => r.id == reminderId);
    if (index == -1) {
      return;
    }
    final current = _reminders[index];
    final next = current.copyWith(isCompleted: !current.isCompleted);
    _reminders[index] = next;
    notifyListeners();
    await _persist();
    await _syncGeofence(next);
    await _notificationService.syncTimeReminder(next);
  }

  /// Pauses or resumes a recurring reminder without deleting it.
  Future<void> setReminderPaused(String reminderId, bool paused) async {
    final index = _reminders.indexWhere((r) => r.id == reminderId);
    if (index == -1) {
      return;
    }
    final next = _reminders[index].copyWith(isPaused: paused);
    _reminders[index] = next;
    notifyListeners();
    await _persist();
    if (paused) {
      await _removeGeofence(reminderId);
      await _notificationService.cancelForReminder(reminderId);
    } else {
      await _syncGeofence(next);
      await _notificationService.syncTimeReminder(next);
    }
  }

  /// Cancels the repeat schedule on [reminderId], reverting it to one-time.
  Future<void> cancelReminderRepeat(String reminderId) async {
    final index = _reminders.indexWhere((r) => r.id == reminderId);
    if (index == -1) {
      return;
    }
    final next = _reminders[index].copyWith(
      recurrence: RecurrenceRule.oneTime,
      customIntervalDays: 1,
      isPaused: false,
    );
    _reminders[index] = next;
    notifyListeners();
    await _persist();
    await _notificationService.syncTimeReminder(next);
  }

  /// Deletes the reminder with [reminderId] and removes any geofence.
  Future<void> deleteReminder(String reminderId) async {
    final before = _reminders.length;
    _reminders.removeWhere((r) => r.id == reminderId);
    if (_reminders.length == before) {
      return;
    }
    notifyListeners();
    await _persist();
    await _removeGeofence(reminderId);
    await _notificationService.cancelForReminder(reminderId);
  }

  /// Adds a new saved place and persists it locally.
  Future<void> addSavedPlace(SavedPlace place) async {
    _savedPlaces.insert(0, place);
    notifyListeners();
    await _persist();
  }

  /// Updates an existing saved place by id and persists it locally.
  Future<void> updateSavedPlace(SavedPlace updated) async {
    final index = _savedPlaces.indexWhere((p) => p.id == updated.id);
    if (index == -1) {
      return;
    }
    _savedPlaces[index] = updated;
    notifyListeners();
    await _persist();
  }

  /// Deletes the saved place with [placeId] and persists the change.
  Future<void> deleteSavedPlace(String placeId) async {
    final before = _savedPlaces.length;
    _savedPlaces.removeWhere((p) => p.id == placeId);
    if (_savedPlaces.length == before) {
      return;
    }
    notifyListeners();
    await _persist();
  }

  /// Updates and persists the user's preferred [ThemeMode].
  Future<void> setThemeMode(ThemeMode mode) async {
    if (_settings.themeMode == mode) {
      return;
    }
    _settings = _settings.copyWith(themeMode: mode);
    notifyListeners();
    await _persist();
  }

  /// Updates and persists the notification preference.
  Future<void> setNotificationsEnabled(bool enabled) async {
    if (_settings.notificationsEnabled == enabled) {
      return;
    }
    _settings = _settings.copyWith(notificationsEnabled: enabled);
    notifyListeners();
    await _persist();
  }

  /// Updates and persists the location preference.
  Future<void> setLocationEnabled(bool enabled) async {
    if (_settings.locationEnabled == enabled) {
      return;
    }
    _settings = _settings.copyWith(locationEnabled: enabled);
    notifyListeners();
    await _persist();
  }

  /// Writes the current state to local storage, recording any failure.
  Future<void> _persist() async {
    final ok = await _storage.save(
      bookmarks: _bookmarks,
      bestScores: _bestScores,
      reminders: _reminders,
      savedPlaces: _savedPlaces,
      customCategories: _customCategories,
      settings: _settings,
    );
    final message = ok ? null : 'Could not save your progress locally.';
    if (message != _lastSaveError) {
      _lastSaveError = message;
      notifyListeners();
    }
  }
}
