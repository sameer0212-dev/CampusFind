import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/app_user.dart';

/// Base authentication and profile exception for CampusFind.
class AuthFailure implements Exception {
  const AuthFailure(this.message, {this.code});

  final String message;
  final String? code;

  @override
  String toString() => message;
}

/// Thrown when a user signs in with an email outside `@students.au.edu.pk`.
class DomainNotAllowedException extends AuthFailure {
  const DomainNotAllowedException([
    super.message =
        'Only Air University student accounts (${AppUser.allowedEmailDomain}) are allowed to sign in to CampusFind.',
  ]) : super(code: 'domain-not-allowed');
}

/// Reads and syncs user profile documents in Firestore `users/{uid}`.
class UserService {
  UserService({FirebaseFirestore? firestore}) : _firestoreOverride = firestore;

  final FirebaseFirestore? _firestoreOverride;
  final Map<String, Future<AppUser>> _inFlightSyncs =
      <String, Future<AppUser>>{};

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _usersCollection =>
      _firestore.collection('users');

  /// Streams the Firestore profile document for [uid].
  Stream<AppUser?> watchUserProfile(String uid) {
    return _usersCollection.doc(uid).snapshots().map((snapshot) {
      if (!snapshot.exists) {
        return null;
      }
      return AppUser.fromFirestore(snapshot);
    });
  }

  /// Streams all campus user profiles ordered by `createdAt` descending.
  ///
  /// Intended for `moderator` and `admin` views permitted by Firestore rules.
  Stream<List<AppUser>> streamAllUsers() {
    return _usersCollection
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map(AppUser.fromFirestore).toList());
  }

  /// Updates a user's RBAC [role] in `users/{uid}` (admin-only per Firestore rules).
  Future<void> updateUserRole({
    required String uid,
    required UserRole role,
  }) async {
    await _usersCollection.doc(uid).update(<String, dynamic>{
      'role': role.value,
    });
  }

  /// Creates `users/{uid}` as a student on first login, or updates `lastLoginAt`
  /// while keeping any existing role (`student`, `moderator`, `admin`).
  Future<AppUser> syncUserProfile(
    User firebaseUser, {
    String? fallbackDisplayName,
    String? fallbackPhotoUrl,
  }) {
    final normalizedEmail = AppUser.normalizeEmail(firebaseUser.email ?? '');
    if (!AppUser.isAllowedEmail(normalizedEmail)) {
      throw const DomainNotAllowedException();
    }

    final existingSync = _inFlightSyncs[firebaseUser.uid];
    if (existingSync != null) {
      return existingSync;
    }

    final syncFuture = _runSyncTransaction(
      firebaseUser,
      normalizedEmail: normalizedEmail,
      fallbackDisplayName: fallbackDisplayName,
      fallbackPhotoUrl: fallbackPhotoUrl,
    ).whenComplete(() {
      _inFlightSyncs.remove(firebaseUser.uid);
    });

    _inFlightSyncs[firebaseUser.uid] = syncFuture;
    return syncFuture;
  }

  Future<AppUser> _runSyncTransaction(
    User firebaseUser, {
    required String normalizedEmail,
    String? fallbackDisplayName,
    String? fallbackPhotoUrl,
  }) async {
    final docRef = _usersCollection.doc(firebaseUser.uid);
    final rawDisplayName =
        firebaseUser.displayName ?? fallbackDisplayName ?? '';
    final resolvedDisplayName = rawDisplayName.trim().isNotEmpty
        ? rawDisplayName.trim()
        : normalizedEmail.split('@').first;
    final resolvedPhotoUrl = _nonEmptyOrNull(
      firebaseUser.photoURL ?? fallbackPhotoUrl,
    );

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(docRef);
      if (!snapshot.exists) {
        transaction.set(docRef, <String, dynamic>{
          'uid': firebaseUser.uid,
          'email': normalizedEmail,
          'displayName': resolvedDisplayName,
          'photoUrl': resolvedPhotoUrl,
          'role': AppUser.inferRoleFromEmail(normalizedEmail).value,
          'campus': AppUser.defaultCampus,
          'createdAt': FieldValue.serverTimestamp(),
          'lastLoginAt': FieldValue.serverTimestamp(),
        });
        return;
      }

      final existingData = snapshot.data();
      final updates = <String, dynamic>{
        'uid': firebaseUser.uid,
        'email': normalizedEmail,
        'displayName': resolvedDisplayName,
        'photoUrl': resolvedPhotoUrl,
        'lastLoginAt': FieldValue.serverTimestamp(),
      };

      // Preserve any existing role/createdAt/campus; only backfill if absent.
      if (existingData == null || existingData['role'] == null) {
        updates['role'] = AppUser.inferRoleFromEmail(normalizedEmail).value;
      }
      if (existingData == null || existingData['campus'] == null) {
        updates['campus'] = AppUser.defaultCampus;
      }
      if (existingData == null || existingData['createdAt'] == null) {
        updates['createdAt'] = FieldValue.serverTimestamp();
      }

      transaction.update(docRef, updates);
    });

    final syncedSnapshot = await docRef.get();
    return AppUser.fromFirestore(syncedSnapshot);
  }

  static String? _nonEmptyOrNull(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return null;
    }
    return trimmed;
  }
}
