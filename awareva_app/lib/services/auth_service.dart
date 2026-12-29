import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Authenticated user profile exposed to the UI.
@immutable
class AuthUser {
  const AuthUser({
    required this.uid,
    required this.email,
    this.displayName,
    this.isFirebaseBacked = false,
  });

  final String uid;
  final String email;
  final String? displayName;
  final bool isFirebaseBacked;
}

/// User-facing authentication error.
class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Authentication service contract supporting Firebase Auth when configured
/// and local offline fallback otherwise.
abstract class AuthService {
  bool get isFirebaseConfigured;
  AuthUser? get currentUser;

  /// Initializes Firebase if configured; never throws when unconfigured.
  Future<void> initialize();

  Future<AuthUser> signIn({
    required String email,
    required String password,
  });

  Future<AuthUser> register({
    required String name,
    required String email,
    required String password,
  });

  Future<void> signOut();
}

/// Default [AuthService] that connects to [FirebaseAuth] when Firebase is
/// configured, and falls back to local [SharedPreferences] storage otherwise.
class AppAuthService implements AuthService {
  static const String _localUsersKey = 'awareva.auth.users.v1';
  static const String _localSessionKey = 'awareva.auth.session.v1';

  bool _firebaseConfigured = false;
  AuthUser? _currentUser;

  @override
  bool get isFirebaseConfigured => _firebaseConfigured;

  @override
  AuthUser? get currentUser => _currentUser;

  @override
  Future<void> initialize() async {
    final isTestBinding = WidgetsBinding.instance.runtimeType
        .toString()
        .contains('TestWidgetsFlutterBinding');
    if (!isTestBinding) {
      try {
        if (Firebase.apps.isEmpty) {
          await Firebase.initializeApp();
        }
        _firebaseConfigured = Firebase.apps.isNotEmpty;
        if (_firebaseConfigured) {
          final fbUser = FirebaseAuth.instance.currentUser;
          if (fbUser != null) {
            _currentUser = AuthUser(
              uid: fbUser.uid,
              email: fbUser.email ?? '',
              displayName: fbUser.displayName,
              isFirebaseBacked: true,
            );
          }
          return;
        }
      } catch (error) {
        _firebaseConfigured = false;
        debugPrint(
          'AppAuthService: Firebase not configured ($error). Using offline auth.',
        );
      }
    }

    await _restoreLocalSession();
  }

  Future<void> _restoreLocalSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_localSessionKey);
      if (raw == null || raw.isEmpty) {
        return;
      }
      final data = jsonDecode(raw) as Map<String, dynamic>;
      _currentUser = AuthUser(
        uid: data['uid'] as String? ?? 'local',
        email: data['email'] as String? ?? '',
        displayName: data['displayName'] as String?,
        isFirebaseBacked: false,
      );
    } catch (_) {
      _currentUser = null;
    }
  }

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();

    if (_firebaseConfigured) {
      try {
        final credential = await FirebaseAuth.instance
            .signInWithEmailAndPassword(
          email: normalizedEmail,
          password: password,
        );
        final fbUser = credential.user;
        if (fbUser == null) {
          throw const AuthException('Sign-in failed. Please try again.');
        }
        _currentUser = AuthUser(
          uid: fbUser.uid,
          email: fbUser.email ?? normalizedEmail,
          displayName: fbUser.displayName,
          isFirebaseBacked: true,
        );
        return _currentUser!;
      } on FirebaseAuthException catch (e) {
        throw AuthException(_mapFirebaseError(e));
      }
    }

    final prefs = await SharedPreferences.getInstance();
    final users = _readLocalUsers(prefs);
    final record = users[normalizedEmail];
    if (record == null) {
      throw const AuthException(
        'No account found for that email. Please register first.',
      );
    }
    if (record['password'] != password) {
      throw const AuthException('Incorrect password. Please try again.');
    }

    final user = AuthUser(
      uid: record['uid'] as String? ?? normalizedEmail,
      email: normalizedEmail,
      displayName: record['displayName'] as String?,
      isFirebaseBacked: false,
    );
    await _saveLocalSession(prefs, user);
    _currentUser = user;
    return user;
  }

  @override
  Future<AuthUser> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final trimmedName = name.trim();
    final normalizedEmail = email.trim().toLowerCase();

    if (_firebaseConfigured) {
      try {
        final credential = await FirebaseAuth.instance
            .createUserWithEmailAndPassword(
          email: normalizedEmail,
          password: password,
        );
        final fbUser = credential.user;
        if (fbUser == null) {
          throw const AuthException('Registration failed. Please try again.');
        }
        if (trimmedName.isNotEmpty) {
          await fbUser.updateDisplayName(trimmedName);
        }
        _currentUser = AuthUser(
          uid: fbUser.uid,
          email: fbUser.email ?? normalizedEmail,
          displayName: trimmedName.isEmpty ? null : trimmedName,
          isFirebaseBacked: true,
        );
        return _currentUser!;
      } on FirebaseAuthException catch (e) {
        throw AuthException(_mapFirebaseError(e));
      }
    }

    final prefs = await SharedPreferences.getInstance();
    final users = _readLocalUsers(prefs);
    if (users.containsKey(normalizedEmail)) {
      throw const AuthException('An account already exists with that email.');
    }

    final uid = 'local_${DateTime.now().microsecondsSinceEpoch}';
    users[normalizedEmail] = <String, dynamic>{
      'uid': uid,
      'displayName': trimmedName,
      'password': password,
    };
    await prefs.setString(_localUsersKey, jsonEncode(users));

    final user = AuthUser(
      uid: uid,
      email: normalizedEmail,
      displayName: trimmedName.isEmpty ? null : trimmedName,
      isFirebaseBacked: false,
    );
    await _saveLocalSession(prefs, user);
    _currentUser = user;
    return user;
  }

  @override
  Future<void> signOut() async {
    if (_firebaseConfigured) {
      await FirebaseAuth.instance.signOut();
    } else {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_localSessionKey);
    }
    _currentUser = null;
  }

  Map<String, Map<String, dynamic>> _readLocalUsers(SharedPreferences prefs) {
    final raw = prefs.getString(_localUsersKey);
    if (raw == null || raw.isEmpty) {
      return <String, Map<String, dynamic>>{};
    }
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map(
        (key, value) => MapEntry(key, Map<String, dynamic>.from(value as Map)),
      );
    } catch (_) {
      return <String, Map<String, dynamic>>{};
    }
  }

  Future<void> _saveLocalSession(SharedPreferences prefs, AuthUser user) async {
    await prefs.setString(
      _localSessionKey,
      jsonEncode(<String, dynamic>{
        'uid': user.uid,
        'email': user.email,
        'displayName': user.displayName,
      }),
    );
  }

  String _mapFirebaseError(FirebaseAuthException error) {
    switch (error.code) {
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Invalid email or password.';
      case 'email-already-in-use':
        return 'An account already exists with that email.';
      case 'weak-password':
        return 'Please choose a stronger password.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a moment and try again.';
      case 'network-request-failed':
        return 'Network error. Check your connection and try again.';
      default:
        return error.message ?? 'Authentication failed. Please try again.';
    }
  }
}
