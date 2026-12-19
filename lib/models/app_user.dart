import 'package:cloud_firestore/cloud_firestore.dart';

/// Role levels stored in `users/{uid}.role`.
enum UserRole {
  student('student', 'Student'),
  moderator('moderator', 'Moderator'),
  admin('admin', 'Admin');

  const UserRole(this.value, this.label);

  final String value;
  final String label;

  bool get isStaff => this == UserRole.moderator || this == UserRole.admin;

  /// Parses a role string from Firestore, defaulting to student.
  static UserRole fromString(String? rawRole) {
    return switch (rawRole?.trim().toLowerCase()) {
      'moderator' => UserRole.moderator,
      'admin' => UserRole.admin,
      _ => UserRole.student,
    };
  }
}

/// Signed-in user profile stored in Firestore `users/{uid}`.
class AppUser {
  const AppUser({
    required this.uid,
    required this.email,
    required this.displayName,
    required this.photoUrl,
    required this.role,
    required this.campus,
    this.createdAt,
    this.lastLoginAt,
  });

  static const String defaultCampus = 'Air University - Islamabad';
  static const String allowedEmailDomain = '@students.au.edu.pk';

  /// Only allow `@students.au.edu.pk` emails with a non-empty username part.
  static bool isAllowedEmail(String? email) {
    if (email == null) return false;
    final normalized = normalizeEmail(email);
    return normalized.endsWith(allowedEmailDomain) &&
        normalized.length > allowedEmailDomain.length;
  }

  static String normalizeEmail(String email) => email.trim().toLowerCase();

  final String uid;
  final String email;
  final String displayName;
  final String? photoUrl;
  final UserRole role;
  final String campus;
  final DateTime? createdAt;
  final DateTime? lastLoginAt;

  /// Creates an [AppUser] from a Cloud Firestore document snapshot.
  factory AppUser.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    final data = snapshot.data() ?? <String, dynamic>{};
    return AppUser(
      uid: (data['uid'] as String?) ?? snapshot.id,
      email: (data['email'] as String? ?? '').trim().toLowerCase(),
      displayName: (data['displayName'] as String? ?? '').trim(),
      photoUrl: _nonEmptyOrNull(data['photoUrl'] as String?),
      role: UserRole.fromString(data['role'] as String?),
      campus: _nonEmptyOrNull(data['campus'] as String?) ?? defaultCampus,
      createdAt: _parseTimestamp(data['createdAt']),
      lastLoginAt: _parseTimestamp(data['lastLoginAt']),
    );
  }

  static String? _nonEmptyOrNull(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return null;
    }
    return trimmed;
  }

  static DateTime? _parseTimestamp(Object? value) {
    if (value is Timestamp) {
      return value.toDate();
    }
    return null;
  }
}
