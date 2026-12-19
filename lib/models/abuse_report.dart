import 'package:cloud_firestore/cloud_firestore.dart';

/// Moderation abuse report stored in Firestore `abuse_reports/{reportId}`.
class AbuseReport {
  const AbuseReport({
    required this.id,
    required this.targetType,
    required this.targetId,
    required this.targetTitle,
    required this.reason,
    required this.details,
    required this.reporterUid,
    required this.reporterEmail,
    this.status = statusOpen,
    this.reviewerNote,
    this.reviewedByUid,
    this.createdAt,
    this.updatedAt,
  });

  static const String targetItem = 'item';
  static const String targetClaim = 'claim';
  static const List<String> targetTypes = <String>[targetItem, targetClaim];

  static const String reasonFakeListing = 'fake_listing';
  static const String reasonOffensiveContent = 'offensive_content';
  static const String reasonSuspiciousClaim = 'suspicious_claim';
  static const String reasonMisleadingInfo = 'misleading_info';
  static const String reasonOther = 'other';

  static const List<String> reasons = <String>[
    reasonFakeListing,
    reasonOffensiveContent,
    reasonSuspiciousClaim,
    reasonMisleadingInfo,
    reasonOther,
  ];

  static const String statusOpen = 'open';
  static const String statusReviewed = 'reviewed';
  static const String statusResolved = 'resolved';
  static const String statusDismissed = 'dismissed';

  static const List<String> statuses = <String>[
    statusOpen,
    statusReviewed,
    statusResolved,
    statusDismissed,
  ];

  static String deterministicId(
    String targetType,
    String targetId,
    String reporterUid,
  ) => '${targetType.trim()}_${targetId.trim()}_${reporterUid.trim()}';

  static String labelForReason(String reason) {
    return switch (reason) {
      reasonFakeListing => 'Fake item listing',
      reasonOffensiveContent => 'Offensive content',
      reasonSuspiciousClaim => 'Suspicious claim',
      reasonMisleadingInfo => 'Misleading information',
      _ => 'Other inappropriate activity',
    };
  }

  final String id;
  final String targetType;
  final String targetId;
  final String targetTitle;
  final String reason;
  final String details;
  final String reporterUid;
  final String reporterEmail;
  final String status;
  final String? reviewerNote;
  final String? reviewedByUid;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isOpen => status == statusOpen;
  bool get isReviewed => status == statusReviewed;
  bool get isResolved => status == statusResolved;
  bool get isDismissed => status == statusDismissed;
  bool get isActionable => isOpen || isReviewed;

  factory AbuseReport.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    final data = snapshot.data() ?? <String, dynamic>{};
    return AbuseReport.fromMap(data, id: snapshot.id);
  }

  factory AbuseReport.fromMap(
    Map<String, dynamic> data, {
    required String id,
  }) {
    final rawTargetType = (data['targetType'] as String? ?? targetItem)
        .trim()
        .toLowerCase();
    final rawReason = (data['reason'] as String? ?? reasonOther)
        .trim()
        .toLowerCase();
    final rawStatus = (data['status'] as String? ?? statusOpen)
        .trim()
        .toLowerCase();

    return AbuseReport(
      id: _nonEmptyOrNull(data['id'] as String?) ?? id,
      targetType: targetTypes.contains(rawTargetType)
          ? rawTargetType
          : targetItem,
      targetId: (data['targetId'] as String? ?? '').trim(),
      targetTitle: (data['targetTitle'] as String? ?? '').trim(),
      reason: reasons.contains(rawReason) ? rawReason : reasonOther,
      details: (data['details'] as String? ?? '').trim(),
      reporterUid: (data['reporterUid'] as String? ?? '').trim(),
      reporterEmail: (data['reporterEmail'] as String? ?? '')
          .trim()
          .toLowerCase(),
      status: statuses.contains(rawStatus) ? rawStatus : statusOpen,
      reviewerNote: _nonEmptyOrNull(data['reviewerNote'] as String?),
      reviewedByUid: _nonEmptyOrNull(data['reviewedByUid'] as String?),
      createdAt: _parseTimestamp(data['createdAt']),
      updatedAt: _parseTimestamp(data['updatedAt']),
    );
  }

  Map<String, dynamic> toFirestore() {
    return <String, dynamic>{
      'id': id,
      'targetType': targetType,
      'targetId': targetId.trim(),
      'targetTitle': targetTitle.trim(),
      'reason': reason,
      'details': details.trim(),
      'reporterUid': reporterUid.trim(),
      'reporterEmail': reporterEmail.trim().toLowerCase(),
      'status': status,
      'reviewerNote': _nonEmptyOrNull(reviewerNote),
      'reviewedByUid': _nonEmptyOrNull(reviewedByUid),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  AbuseReport copyWith({
    String? id,
    String? status,
    String? reviewerNote,
    String? reviewedByUid,
  }) {
    return AbuseReport(
      id: id ?? this.id,
      targetType: targetType,
      targetId: targetId,
      targetTitle: targetTitle,
      reason: reason,
      details: details,
      reporterUid: reporterUid,
      reporterEmail: reporterEmail,
      status: status ?? this.status,
      reviewerNote: reviewerNote ?? this.reviewerNote,
      reviewedByUid: reviewedByUid ?? this.reviewedByUid,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  static String? _nonEmptyOrNull(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }

  static DateTime? _parseTimestamp(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }
}
