import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../exceptions/auth_exceptions.dart';
import '../mappers/app_user_mapper.dart';
import '../mappers/firestore_timestamp_utils.dart';
import '../models/app_user.dart';

class AuthRepository {
  AuthRepository({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  Completer<AppUser?>? _pendingRegistration;

  CollectionReference<Map<String, dynamic>> get _usersCol =>
      _firestore.collection('users');

  String? get currentUserId => _auth.currentUser?.uid;

  Stream<AppUser?> authStateChanges() {
    return _auth
        .authStateChanges()
        .asyncMap((firebaseUser) async {
          if (firebaseUser == null) return null;
          return _resolveAppUser(firebaseUser);
        })
        .distinct();
  }

  Future<AppUser?> getCurrentAppUser() async {
    final user = _auth.currentUser;
    if (user == null) return null;
    return _resolveAppUser(user);
  }

  Future<AppUser> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final trimmedName = name.trim();
    final trimmedEmail = email.trim();
    final completer = Completer<AppUser?>();
    _pendingRegistration = completer;

    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: trimmedEmail,
        password: password,
      );

      final user = credential.user!;
      await user.updateDisplayName(trimmedName);

      final appUser = AppUser(
        uid: user.uid,
        name: trimmedName,
        email: trimmedEmail,
        createdAt: DateTime.now(),
      );

      await _usersCol.doc(user.uid).set(AppUserMapper.toFirestore(appUser));
      if (!completer.isCompleted) {
        completer.complete(appUser);
      }
      return appUser;
    } on FirebaseAuthException catch (e) {
      if (!completer.isCompleted) {
        completer.complete(null);
      }
      throw _mapAuthException(e);
    } catch (e) {
      if (!completer.isCompleted) {
        completer.complete(null);
      }
      rethrow;
    } finally {
      if (identical(_pendingRegistration, completer)) {
        _pendingRegistration = null;
      }
    }
  }

  Future<AppUser> login({
    required String email,
    required String password,
  }) async {
    try {
      await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      final appUser = await getCurrentAppUser();
      if (appUser == null) {
        throw const AuthFailureException(
          code: 'user-not-found',
          message: 'Could not load user profile.',
        );
      }
      return appUser;
    } on FirebaseAuthException catch (e) {
      throw _mapAuthException(e);
    }
  }

  Future<void> logout() async {
    try {
      await _auth.signOut();
    } on FirebaseAuthException catch (e) {
      throw _mapAuthException(e);
    }
  }

  Future<AppUser> _resolveAppUser(User user) async {
    final pending = _pendingRegistration;
    if (pending != null) {
      final registered = await pending.future;
      if (registered != null && registered.uid == user.uid) {
        return registered;
      }
    }

    try {
      final doc = await _usersCol.doc(user.uid).get();
      if (doc.exists) {
        return AppUserMapper.fromSnapshot(doc);
      }

      final fallback = _fallbackAppUser(user);
      await _usersCol.doc(user.uid).set(AppUserMapper.toFirestore(fallback));
      return fallback;
    } catch (_) {
      return _fallbackAppUser(user);
    }
  }

  AppUser _fallbackAppUser(User user) {
    final displayName = user.displayName?.trim() ?? '';
    final email = user.email ?? '';
    return AppUser(
      uid: user.uid,
      name: displayName.isNotEmpty
          ? displayName
          : (email.contains('@') ? email.split('@').first : 'Customer'),
      email: email,
      createdAt: user.metadata.creationTime ?? kFirestoreEpochFallback,
    );
  }

  AuthFailureException _mapAuthException(FirebaseAuthException e) {
    final String message;
    switch (e.code) {
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
        message = 'Incorrect email or password.';
      case 'email-already-in-use':
        message = 'An account with this email already exists.';
      case 'weak-password':
        message = 'Password must be at least 6 characters.';
      case 'invalid-email':
        message = 'Enter a valid email address.';
      case 'too-many-requests':
        message = 'Too many attempts. Try again in a moment.';
      case 'network-request-failed':
        message = 'No internet connection.';
      default:
        message = e.message ?? 'Authentication failed (${e.code}).';
    }
    return AuthFailureException(code: e.code, message: message);
  }
}
