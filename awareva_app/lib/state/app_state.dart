import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// App-wide state for bookmarked topics and best quiz scores.
///
/// Persists changes locally with [SharedPreferences] so everything works
/// offline.
class AppState extends ChangeNotifier {
  static const String _bookmarksKey = 'awareva.bookmarks';
  static const String _bestScoresKey = 'awareva.bestScores';

  final Set<String> _bookmarks = <String>{};
  final Map<String, int> _bestScores = <String, int>{};

  bool _loaded = false;

  /// Whether persisted data has been loaded from disk.
  bool get isLoaded => _loaded;

  /// Ids of all bookmarked topics.
  Set<String> get bookmarks => Set.unmodifiable(_bookmarks);

  /// Best score per topic id.
  Map<String, int> get bestScores => Map.unmodifiable(_bestScores);

  /// Loads bookmarks and best scores from local storage.
  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();

    _bookmarks
      ..clear()
      ..addAll(prefs.getStringList(_bookmarksKey) ?? const <String>[]);

    _bestScores.clear();
    final rawScores = prefs.getString(_bestScoresKey);
    if (rawScores != null && rawScores.isNotEmpty) {
      final decoded = jsonDecode(rawScores);
      if (decoded is Map<String, dynamic>) {
        decoded.forEach((topicId, score) {
          if (score is num) {
            _bestScores[topicId] = score.toInt();
          }
        });
      }
    }

    _loaded = true;
    notifyListeners();
  }

  /// Whether the topic with [topicId] is bookmarked.
  bool isBookmarked(String topicId) => _bookmarks.contains(topicId);

  /// Adds or removes [topicId] from bookmarks and persists the change.
  Future<void> toggleBookmark(String topicId) async {
    if (!_bookmarks.remove(topicId)) {
      _bookmarks.add(topicId);
    }
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_bookmarksKey, _bookmarks.toList()..sort());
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

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_bestScoresKey, jsonEncode(_bestScores));
    return true;
  }
}
