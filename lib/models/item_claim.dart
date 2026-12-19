import 'package:cloud_firestore/cloud_firestore.dart';

import 'lost_found_item.dart';

/// Ownership or handover claim stored in Firestore `claims/{claimId}`.
class ItemClaim {
  const ItemClaim({
    required this.id,
    required this.itemId,
    required this.itemTitle,
    required this.itemType,
    required this.posterUid,
    required this.claimantUid,
    required this.claimantName,
    required this.claimantEmail,
    required this.verificationDetails,
    this.verificationAnswer,
    this.contactNote,
    this.status = statusPending,
    this.reviewerNote,
    this.handoverConfirmed = false,
    this.handoverConfirmedAt,
    this.enteredHandoverCode,
    this.createdAt,
    this.updatedAt,
  });

  static const String statusPending = 'pending';
  static const String statusApproved = 'approved';
  static const String statusRejected = 'rejected';
  static const String statusWithdrawn = 'withdrawn';
  static const List<String> statuses = <String>[
    statusPending,
    statusApproved,
    statusRejected,
    statusWithdrawn,
  ];

  /// Builds the deterministic claim document ID ensuring one claim per user per item.
  static String deterministicId(String itemId, String claimantUid) =>
      '${itemId.trim()}_${claimantUid.trim()}';

  final String id;
  final String itemId;
  final String itemTitle;
  final String itemType;
  final String posterUid;
  final String claimantUid;
  final String claimantName;
  final String claimantEmail;
  final String verificationDetails;
  final String? verificationAnswer;
  final String? contactNote;
  final String status;
  final String? reviewerNote;
  final bool handoverConfirmed;
  final DateTime? handoverConfirmedAt;
  final String? enteredHandoverCode;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isPending => status == statusPending;
  bool get isApproved => status == statusApproved;
  bool get isRejected => status == statusRejected;
  bool get isWithdrawn => status == statusWithdrawn;
  bool get isDecided => !isPending;
  bool get isLostItem => itemType == LostFoundItem.typeLost;
  bool get isFoundItem => itemType == LostFoundItem.typeFound;

  /// Creates an [ItemClaim] from a Cloud Firestore document snapshot.
  factory ItemClaim.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    final data = snapshot.data() ?? <String, dynamic>{};
    return ItemClaim.fromMap(data, id: snapshot.id);
  }

  /// Creates an [ItemClaim] from a raw map and document [id].
  factory ItemClaim.fromMap(
    Map<String, dynamic> data, {
    required String id,
  }) {
    final rawType = (data['itemType'] as String? ?? LostFoundItem.typeLost)
        .trim()
        .toLowerCase();
    final normalizedType = LostFoundItem.types.contains(rawType)
        ? rawType
        : LostFoundItem.typeLost;

    final rawStatus = (data['status'] as String? ?? statusPending)
        .trim()
        .toLowerCase();
    final normalizedStatus = statuses.contains(rawStatus)
        ? rawStatus
        : statusPending;

    return ItemClaim(
      id: _nonEmptyOrNull(data['id'] as String?) ?? id,
      itemId: (data['itemId'] as String? ?? '').trim(),
      itemTitle: (data['itemTitle'] as String? ?? '').trim(),
      itemType: normalizedType,
      posterUid: (data['posterUid'] as String? ?? '').trim(),
      claimantUid: (data['claimantUid'] as String? ?? '').trim(),
      claimantName: (data['claimantName'] as String? ?? '').trim(),
      claimantEmail: (data['claimantEmail'] as String? ?? '')
          .trim()
          .toLowerCase(),
      verificationDetails: (data['verificationDetails'] as String? ?? '').trim(),
      verificationAnswer: _nonEmptyOrNull(
        data['verificationAnswer'] as String?,
      ),
      contactNote: _nonEmptyOrNull(data['contactNote'] as String?),
      status: normalizedStatus,
      reviewerNote: _nonEmptyOrNull(data['reviewerNote'] as String?),
      handoverConfirmed: data['handoverConfirmed'] == true,
      handoverConfirmedAt: _parseTimestamp(data['handoverConfirmedAt']),
      enteredHandoverCode: _nonEmptyOrNull(
        data['enteredHandoverCode'] as String?,
      ),
      createdAt: _parseTimestamp(data['createdAt']),
      updatedAt: _parseTimestamp(data['updatedAt']),
    );
  }

  /// Serializes this claim to a Firestore-ready map.
  ///
  /// Uses `FieldValue.serverTimestamp()` for `updatedAt` and, unless
  /// [preserveCreatedAt] is `true` with an existing [createdAt], for `createdAt`.
  Map<String, dynamic> toFirestore({bool preserveCreatedAt = false}) {
    return <String, dynamic>{
      'id': id,
      'itemId': itemId.trim(),
      'itemTitle': itemTitle.trim(),
      'itemType': itemType,
      'posterUid': posterUid.trim(),
      'claimantUid': claimantUid.trim(),
      'claimantName': claimantName.trim(),
      'claimantEmail': claimantEmail.trim().toLowerCase(),
      'verificationDetails': verificationDetails.trim(),
      'verificationAnswer': _nonEmptyOrNull(verificationAnswer),
      'contactNote': _nonEmptyOrNull(contactNote),
      'status': status,
      'reviewerNote': _nonEmptyOrNull(reviewerNote),
      'handoverConfirmed': handoverConfirmed,
      'handoverConfirmedAt': handoverConfirmedAt != null
          ? Timestamp.fromDate(handoverConfirmedAt!)
          : null,
      'enteredHandoverCode': _nonEmptyOrNull(enteredHandoverCode),
      'createdAt': preserveCreatedAt && createdAt != null
          ? Timestamp.fromDate(createdAt!)
          : FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  /// Returns a copy of this claim with the provided fields updated.
  ItemClaim copyWith({
    String? id,
    String? itemId,
    String? itemTitle,
    String? itemType,
    String? posterUid,
    String? claimantUid,
    String? claimantName,
    String? claimantEmail,
    String? verificationDetails,
    String? verificationAnswer,
    bool clearVerificationAnswer = false,
    String? contactNote,
    bool clearContactNote = false,
    String? status,
    String? reviewerNote,
    bool clearReviewerNote = false,
    bool? handoverConfirmed,
    DateTime? handoverConfirmedAt,
    bool clearHandoverConfirmedAt = false,
    String? enteredHandoverCode,
    bool clearEnteredHandoverCode = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ItemClaim(
      id: id ?? this.id,
      itemId: itemId ?? this.itemId,
      itemTitle: itemTitle ?? this.itemTitle,
      itemType: itemType ?? this.itemType,
      posterUid: posterUid ?? this.posterUid,
      claimantUid: claimantUid ?? this.claimantUid,
      claimantName: claimantName ?? this.claimantName,
      claimantEmail: claimantEmail ?? this.claimantEmail,
      verificationDetails: verificationDetails ?? this.verificationDetails,
      verificationAnswer: clearVerificationAnswer
          ? null
          : (verificationAnswer ?? this.verificationAnswer),
      contactNote: clearContactNote ? null : (contactNote ?? this.contactNote),
      status: status ?? this.status,
      reviewerNote: clearReviewerNote
          ? null
          : (reviewerNote ?? this.reviewerNote),
      handoverConfirmed: handoverConfirmed ?? this.handoverConfirmed,
      handoverConfirmedAt: clearHandoverConfirmedAt
          ? null
          : (handoverConfirmedAt ?? this.handoverConfirmedAt),
      enteredHandoverCode: clearEnteredHandoverCode
          ? null
          : (enteredHandoverCode ?? this.enteredHandoverCode),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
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
    if (value is DateTime) {
      return value;
    }
    return null;
  }
}
