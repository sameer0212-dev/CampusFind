import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// Role levels stored in `users/{uid}.role`.
enum UserRole {
  student('student', 'Student'),
  faculty('faculty', 'Faculty Member'),
  moderator('moderator', 'Moderator'),
  admin('admin', 'Admin');

  const UserRole(this.value, this.label);

  final String value;
  final String label;

  bool get isStaff => this == UserRole.moderator || this == UserRole.admin;
  bool get isFaculty => this == UserRole.faculty;

  /// Parses a role string from Firestore, defaulting to student.
  static UserRole fromString(String? rawRole) {
    return switch (rawRole?.trim().toLowerCase()) {
      'faculty' => UserRole.faculty,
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
    this.points = 0,
    this.returnedCount = 0,
    this.abuseStrikes = 0,
    this.isBanned = false,
    this.banReason,
    this.bannedUntil,
  });

  static const String defaultCampus = 'Air University - Islamabad';
  static const String allowedEmailDomain = '@students.au.edu.pk';
  static const String debugFacultyTestEmail = 'muaikashijin@gmail.com';

  /// Only allow `@students.au.edu.pk` emails with a non-empty username part,
  /// plus a temporary debug-only exception for [debugFacultyTestEmail].
  static bool isAllowedEmail(String? email) {
    if (email == null) return false;
    final normalized = normalizeEmail(email);
    if (kDebugMode && normalized == debugFacultyTestEmail) {
      debugPrint(
        '[AppUser] Debug test account domain bypass used for $normalized',
      );
      return true;
    }
    return normalized.endsWith(allowedEmailDomain) &&
        normalized.length > allowedEmailDomain.length;
  }

  static String normalizeEmail(String email) => email.trim().toLowerCase();

  /// Infers role from email: numeric local part before `@students.au.edu.pk`
  /// is a student; otherwise faculty.
  static UserRole inferRoleFromEmail(String email) {
    final normalized = normalizeEmail(email);
    final atIndex = normalized.indexOf('@');
    if (atIndex <= 0) return UserRole.student;
    final localPart = normalized.substring(0, atIndex);
    return RegExp(r'^\d+$').hasMatch(localPart)
        ? UserRole.student
        : UserRole.faculty;
  }

  final String uid;
  final String email;
  final String displayName;
  final String? photoUrl;
  final UserRole role;
  final String campus;
  final DateTime? createdAt;
  final DateTime? lastLoginAt;
  final int points;
  final int returnedCount;
  final int abuseStrikes;
  final bool isBanned;
  final String? banReason;
  final DateTime? bannedUntil;

  bool get isCurrentlyBanned =>
      isBanned ||
      (bannedUntil != null && bannedUntil!.isAfter(DateTime.now()));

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
      points: (data['points'] as num?)?.toInt() ?? 0,
      returnedCount: (data['returnedCount'] as num?)?.toInt() ?? 0,
      abuseStrikes: (data['abuseStrikes'] as num?)?.toInt() ?? 0,
      isBanned: data['isBanned'] == true,
      banReason: _nonEmptyOrNull(data['banReason'] as String?),
      bannedUntil: _parseTimestamp(data['bannedUntil']),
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
