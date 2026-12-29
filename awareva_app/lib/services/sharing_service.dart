import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/reminder.dart';
import 'auth_service.dart';

/// Typed exception thrown when a sharing or access-control check fails.
class SharingException implements Exception {
  const SharingException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Contract for secure reminder sharing with ownership & access enforcement.
abstract class SharingService {
  bool canView(Reminder reminder, AuthUser? user);
  bool canManageSharing(Reminder reminder, AuthUser? user);

  Future<Reminder> inviteUser({
    required Reminder reminder,
    required String inviteeEmail,
    required AuthUser? actor,
  });

  Future<Reminder> revokeUser({
    required Reminder reminder,
    required String emailToRemove,
    required AuthUser? actor,
  });
}

/// Enforces ownership, registered-user verification, and collaborator access
/// rules locally (matching `firestore.rules` for Firebase deployments).
class AppSharingService implements SharingService {
  static const String _localUsersKey = 'awareva.auth.users.v1';

  @override
  bool canView(Reminder reminder, AuthUser? user) {
    if (user == null) {
      return false;
    }
    if (reminder.ownerId.isEmpty && reminder.ownerEmail.isEmpty) {
      return true;
    }
    final actorEmail = user.email.trim().toLowerCase();
    if (reminder.ownerId == user.uid ||
        reminder.ownerEmail.toLowerCase() == actorEmail) {
      return true;
    }
    return reminder.sharedWithEmails
        .any((e) => e.toLowerCase() == actorEmail);
  }

  @override
  bool canManageSharing(Reminder reminder, AuthUser? user) {
    if (user == null) {
      return false;
    }
    if (reminder.ownerId.isEmpty && reminder.ownerEmail.isEmpty) {
      return true;
    }
    final actorEmail = user.email.trim().toLowerCase();
    return reminder.ownerId == user.uid ||
        reminder.ownerEmail.toLowerCase() == actorEmail;
  }

  @override
  Future<Reminder> inviteUser({
    required Reminder reminder,
    required String inviteeEmail,
    required AuthUser? actor,
  }) async {
    if (actor == null) {
      throw const SharingException('Sign in to share reminders.');
    }
    if (!canManageSharing(reminder, actor)) {
      throw const SharingException(
        'Only the reminder owner can invite collaborators.',
      );
    }

    final normalized = inviteeEmail.trim().toLowerCase();
    if (normalized.isEmpty) {
      throw const SharingException('Enter an email address to invite.');
    }
    if (normalized == actor.email.trim().toLowerCase()) {
      throw const SharingException('You already own this reminder.');
    }

    final isRegistered = await _isRegisteredUser(normalized);
    if (!isRegistered) {
      throw const SharingException(
        'No registered user found with that email address.',
      );
    }

    if (reminder.sharedWithEmails.any((e) => e.toLowerCase() == normalized)) {
      throw const SharingException('This user already has access.');
    }

    final updatedList = <String>[...reminder.sharedWithEmails, normalized];
    return reminder.copyWith(
      ownerId: reminder.ownerId.isEmpty ? actor.uid : reminder.ownerId,
      ownerEmail:
          reminder.ownerEmail.isEmpty ? actor.email : reminder.ownerEmail,
      sharedWithEmails: updatedList,
    );
  }

  @override
  Future<Reminder> revokeUser({
    required Reminder reminder,
    required String emailToRemove,
    required AuthUser? actor,
  }) async {
    if (actor == null) {
      throw const SharingException('Sign in to manage sharing.');
    }
    if (!canManageSharing(reminder, actor)) {
      throw const SharingException(
        'Only the reminder owner can remove collaborators.',
      );
    }
    final normalized = emailToRemove.trim().toLowerCase();
    final updatedList = reminder.sharedWithEmails
        .where((e) => e.toLowerCase() != normalized)
        .toList(growable: false);
    return reminder.copyWith(sharedWithEmails: updatedList);
  }

  Future<bool> _isRegisteredUser(String normalizedEmail) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_localUsersKey);
    if (raw == null || raw.isEmpty) {
      return false;
    }
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.containsKey(normalizedEmail);
    } catch (_) {
      return false;
    }
  }
}
