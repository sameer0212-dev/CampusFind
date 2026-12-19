import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/abuse_report.dart';

/// Thrown for user-facing abuse report errors without exposing raw Firebase errors.
class AbuseReportException implements Exception {
  const AbuseReportException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Handles moderation abuse reports in Firestore `abuse_reports`.
class AbuseReportService {
  AbuseReportService({FirebaseFirestore? firestore})
    : _firestoreOverride = firestore;

  final FirebaseFirestore? _firestoreOverride;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _reportsCollection =>
      _firestore.collection('abuse_reports');

  /// Submits a new abuse report with a deterministic ID preventing duplicate
  /// spam reports for the same target by the same user.
  Future<AbuseReport> submitReport(AbuseReport report) async {
    final details = report.details.trim();
    if (details.length < 10) {
      throw const AbuseReportException(
        'Please provide at least 10 characters explaining the issue.',
      );
    }
    if (details.length > 500) {
      throw const AbuseReportException(
        'Report details must be 500 characters or fewer.',
      );
    }

    final docId = AbuseReport.deterministicId(
      report.targetType,
      report.targetId,
      report.reporterUid,
    );
    final docRef = _reportsCollection.doc(docId);

    try {
      final existing = await docRef.get();
      if (existing.exists) {
        throw const AbuseReportException(
          'You have already reported this content. Campus staff will review it.',
        );
      }

      final toSave = report.copyWith(id: docId, status: AbuseReport.statusOpen);
      await docRef.set(toSave.toFirestore());
      return toSave;
    } on AbuseReportException {
      rethrow;
    } on FirebaseException catch (e) {
      if (e.code == 'already-exists') {
        throw const AbuseReportException(
          'You have already reported this content.',
        );
      }
      if (e.code == 'permission-denied') {
        throw const AbuseReportException(
          'You do not have permission to submit this report.',
        );
      }
      throw const AbuseReportException(
        'Could not submit report right now. Please try again.',
      );
    }
  }

  /// Streams all abuse reports ordered by `createdAt` descending (staff only).
  Stream<List<AbuseReport>> streamAllReports() {
    return _reportsCollection
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs.map(AbuseReport.fromFirestore).toList(),
        );
  }

  /// Updates an abuse report status (staff only per Firestore rules).
  Future<void> reviewReport({
    required String reportId,
    required String reviewerUid,
    required String status,
    String? reviewerNote,
  }) async {
    if (status != AbuseReport.statusReviewed &&
        status != AbuseReport.statusResolved &&
        status != AbuseReport.statusDismissed) {
      throw const AbuseReportException('Unsupported report status.');
    }

    try {
      await _reportsCollection.doc(reportId.trim()).update(<String, dynamic>{
        'status': status,
        'reviewedByUid': reviewerUid.trim(),
        'reviewerNote': _nonEmptyOrNull(reviewerNote),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        throw const AbuseReportException(
          'Staff privileges are required to review reports.',
        );
      }
      throw const AbuseReportException(
        'Could not update report status right now. Please try again.',
      );
    }
  }

  static String? _nonEmptyOrNull(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }
}
