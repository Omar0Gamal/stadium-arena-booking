import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/app_user.dart';

class AuthRepository {
  AuthRepository({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _usersCol =>
      _firestore.collection('users');

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  User? get currentFirebaseUser => _auth.currentUser;

  Future<AppUser?> getCurrentAppUser() async {
    final user = _auth.currentUser;
    if (user == null) return null;

    final doc = await _usersCol.doc(user.uid).get();
    if (doc.exists) {
      return AppUser.fromFirestore(doc);
    }

    final fallback = AppUser(
      uid: user.uid,
      name: (user.displayName?.trim().isNotEmpty ?? false)
          ? user.displayName!.trim()
          : (user.email?.split('@').first ?? 'Customer'),
      email: user.email ?? '',
      createdAt: DateTime.now(),
    );
    await _usersCol.doc(user.uid).set(fallback.toFirestore());
    return fallback;
  }

  Future<AppUser> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final trimmedName = name.trim();
    final trimmedEmail = email.trim();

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

    await _usersCol.doc(user.uid).set(appUser.toFirestore());
    return appUser;
  }

  Future<AppUser> login({
    required String email,
    required String password,
  }) async {
    await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    final appUser = await getCurrentAppUser();
    if (appUser == null) {
      throw FirebaseAuthException(
        code: 'user-not-found',
        message: 'Could not load user profile.',
      );
    }
    return appUser;
  }

  Future<void> logout() => _auth.signOut();
}
