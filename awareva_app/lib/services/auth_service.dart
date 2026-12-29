import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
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

  Map<String, dynamic> toJson() => <String, dynamic>{
        'uid': uid,
        'email': email,
        'displayName': displayName,
        'isFirebaseBacked': isFirebaseBacked,
      };

  factory AuthUser.fromJson(Map<String, dynamic> json) => AuthUser(
        uid: json['uid'] as String? ?? '',
        email: json['email'] as String? ?? '',
        displayName: json['displayName'] as String?,
        isFirebaseBacked: json['isFirebaseBacked'] as bool? ?? false,
      );
}

/// User-facing authentication error.
class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Encrypted key-value store for persisting the authenticated session.
abstract class SecureSessionStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// Uses [FlutterSecureStorage] on device (Android Keystore / iOS Keychain) and
/// falls back to [SharedPreferences] when platform channels are unavailable
/// (e.g. in widget tests).
class PlatformSecureSessionStore implements SecureSessionStore {
  PlatformSecureSessionStore({FlutterSecureStorage? secureStorage})
      : _secureStorage = secureStorage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _secureStorage;

  bool get _isTestBinding => WidgetsBinding.instance.runtimeType
      .toString()
      .contains('TestWidgetsFlutterBinding');

  @override
  Future<String?> read(String key) async {
    if (!_isTestBinding) {
      try {
        return await _secureStorage.read(key: key);
      } on MissingPluginException {
        // Fall through to SharedPreferences.
      } on PlatformException catch (e) {
        debugPrint('SecureSessionStore: read fallback ($e)');
      }
    }
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(key);
  }

  @override
  Future<void> write(String key, String value) async {
    if (!_isTestBinding) {
      try {
        await _secureStorage.write(key: key, value: value);
        return;
      } on MissingPluginException {
        // Fall through to SharedPreferences.
      } on PlatformException catch (e) {
        debugPrint('SecureSessionStore: write fallback ($e)');
      }
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, value);
  }

  @override
  Future<void> delete(String key) async {
    if (!_isTestBinding) {
      try {
        await _secureStorage.delete(key: key);
        return;
      } on MissingPluginException {
        // Fall through to SharedPreferences.
      } on PlatformException catch (e) {
        debugPrint('SecureSessionStore: delete fallback ($e)');
      }
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(key);
  }
}

/// Authentication service contract supporting Firebase Auth when configured
/// and encrypted session persistence across restarts.
abstract class AuthService {
  bool get isFirebaseConfigured;
  AuthUser? get currentUser;

  /// Initializes Firebase (if configured) and restores any persisted session.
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

  Future<AuthUser> updateDisplayName(String name);

  Future<void> sendPasswordResetEmail({required String email});

  Future<void> signOut();
}

/// Default [AuthService] that connects to [FirebaseAuth] when configured,
/// persists the active session in [SecureSessionStore], and supports offline
/// accounts when Firebase is not configured.
class AppAuthService implements AuthService {
  AppAuthService({SecureSessionStore? sessionStore})
      : _sessionStore = sessionStore ?? PlatformSecureSessionStore();

  static const String _localUsersKey = 'awareva.auth.users.v1';
  static const String sessionStorageKey = 'awareva.auth.session.v1';

  final SecureSessionStore _sessionStore;

  bool _firebaseConfigured = false;
  AuthUser? _currentUser;

  @override
  bool get isFirebaseConfigured => _firebaseConfigured;

  @override
  AuthUser? get currentUser => _currentUser;

  bool get _isTestBinding => WidgetsBinding.instance.runtimeType
      .toString()
      .contains('TestWidgetsFlutterBinding');

  @override
  Future<void> initialize() async {
    if (!_isTestBinding) {
      try {
        if (Firebase.apps.isEmpty) {
          await Firebase.initializeApp();
        }
        _firebaseConfigured = Firebase.apps.isNotEmpty;
        if (_firebaseConfigured) {
          var fbUser = FirebaseAuth.instance.currentUser;
          fbUser ??= await FirebaseAuth.instance
              .authStateChanges()
              .first
              .timeout(const Duration(seconds: 2), onTimeout: () => null);
          if (fbUser != null) {
            final user = AuthUser(
              uid: fbUser.uid,
              email: fbUser.email ?? '',
              displayName: fbUser.displayName,
              isFirebaseBacked: true,
            );
            _currentUser = user;
            await _persistSession(user);
            return;
          }
          await _clearPersistedSession();
          _currentUser = null;
          return;
        }
      } catch (error) {
        _firebaseConfigured = false;
        debugPrint(
          'AppAuthService: Firebase not configured ($error). Using secure local session.',
        );
      }
    }

    await _restorePersistedSession();
  }

  Future<void> _restorePersistedSession() async {
    try {
      final raw = await _sessionStore.read(sessionStorageKey);
      if (raw == null || raw.isEmpty) {
        _currentUser = null;
        return;
      }
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final user = AuthUser.fromJson(data);
      _currentUser = user.email.isEmpty ? null : user;
    } catch (_) {
      _currentUser = null;
    }
  }

  Future<void> _persistSession(AuthUser user) async {
    await _sessionStore.write(sessionStorageKey, jsonEncode(user.toJson()));
  }

  Future<void> _clearPersistedSession() async {
    await _sessionStore.delete(sessionStorageKey);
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
        final user = AuthUser(
          uid: fbUser.uid,
          email: fbUser.email ?? normalizedEmail,
          displayName: fbUser.displayName,
          isFirebaseBacked: true,
        );
        await _persistSession(user);
        _currentUser = user;
        return user;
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
    await _persistSession(user);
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
        final user = AuthUser(
          uid: fbUser.uid,
          email: fbUser.email ?? normalizedEmail,
          displayName: trimmedName.isEmpty ? null : trimmedName,
          isFirebaseBacked: true,
        );
        await _persistSession(user);
        _currentUser = user;
        return user;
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
    await _persistSession(user);
    _currentUser = user;
    return user;
  }

  @override
  Future<AuthUser> updateDisplayName(String name) async {
    final current = _currentUser;
    if (current == null) {
      throw const AuthException('Sign in to edit your profile.');
    }
    final trimmed = name.trim();
    if (trimmed.length < 2) {
      throw const AuthException('Full name must be at least 2 characters.');
    }

    if (_firebaseConfigured) {
      await FirebaseAuth.instance.currentUser?.updateDisplayName(trimmed);
    }

    final updated = AuthUser(
      uid: current.uid,
      email: current.email,
      displayName: trimmed,
      isFirebaseBacked: current.isFirebaseBacked,
    );
    await _persistSession(updated);
    _currentUser = updated;
    return updated;
  }

  @override
  Future<void> sendPasswordResetEmail({required String email}) async {
    final normalizedEmail = email.trim().toLowerCase();

    if (_firebaseConfigured) {
      try {
        await FirebaseAuth.instance.sendPasswordResetEmail(
          email: normalizedEmail,
        );
        return;
      } on FirebaseAuthException catch (e) {
        if (e.code == 'user-not-found') {
          throw const AuthException(
            'No account was found for that email address.',
          );
        }
        throw AuthException(_mapFirebaseError(e));
      }
    }

    final prefs = await SharedPreferences.getInstance();
    final users = _readLocalUsers(prefs);
    if (!users.containsKey(normalizedEmail)) {
      throw const AuthException(
        'No account was found for that email address.',
      );
    }
  }

  @override
  Future<void> signOut() async {
    if (_firebaseConfigured) {
      await FirebaseAuth.instance.signOut();
    }
    await _clearPersistedSession();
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
