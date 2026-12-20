import 'package:cloud_firestore/cloud_firestore.dart';

import 'item_location.dart';

/// Lost or found item report stored in Firestore `items/{itemId}`.
class LostFoundItem {
  const LostFoundItem({
    required this.id,
    required this.type,
    required this.title,
    required this.description,
    required this.category,
    required this.campusLocation,
    required this.incidentDate,
    this.createdAt,
    this.updatedAt,
    this.imageUrl,
    this.status = statusOpen,
    required this.postedByUid,
    required this.postedByName,
    required this.postedByEmail,
    this.hasVerificationQuestion = false,
    this.isPhotoSensitive = false,
    this.isPriority = false,
    this.posterPoints = 0,
    this.archivedAt,
    this.activeClaimCount = 0,
    this.approvedClaimCount = 0,
    this.approvedUnconfirmedCount = 0,
    this.lastClaimId,
    this.location,
  });

  static const String typeLost = 'lost';
  static const String typeFound = 'found';
  static const List<String> types = <String>[typeLost, typeFound];

  static const String statusOpen = 'open';
  static const String statusClaimed = 'claimed';
  static const String statusResolved = 'resolved';
  static const String statusArchived = 'archived';
  static const List<String> statuses = <String>[
    statusOpen,
    statusClaimed,
    statusResolved,
    statusArchived,
  ];

  static const List<String> categories = <String>[
    'Electronics',
    'ID Cards & Documents',
    'Books & Stationery',
    'Wallets & Bags',
    'Keys',
    'Accessories',
    'Other',
  ];

  static const List<String> campusLocations = <String>[
    'A-Block',
    'B-Block',
    'C-Block',
    'Mini-Block',
    'NCSA-Block',
    'FMC-Block',
    'Admin-Block',
    'LTC-Block',
    'IAA-Block',
    'IAA-Block Stairs',
    'Library',
    'Auditorium',
    'Main Sports Complex',
    'Outdoor Sports Ground / Futsal Courts',
    'Upper Cafe',
    'Lower Cafe',
    'Cafe Stairs',
    'Upper Cafe Parking',
    'Lower Cafe Parking',
    'Cafe Parking',
    'FMC Parking',
    'C-Block Parking',
    'Sitting Area Outside A-Block',
    'Sitting Area Outside B-Block',
    'Sitting Area Outside C-Block',
    'Lecture Hall',
    'Conference Hall',
    'Boys Common Room',
    'Girls Common Room',
    'Student Affairs Centre',
    'Gate Area',
    'Outside of University',
  ];

  final String id;
  final String type;
  final String title;
  final String description;
  final String category;
  final String campusLocation;
  final DateTime incidentDate;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String? imageUrl;
  final String status;
  final String postedByUid;
  final String postedByName;
  final String postedByEmail;
  final bool hasVerificationQuestion;
  final bool isPhotoSensitive;
  final bool isPriority;
  final int posterPoints;
  final DateTime? archivedAt;
  final int activeClaimCount;
  final int approvedClaimCount;
  final int approvedUnconfirmedCount;
  final String? lastClaimId;
  final ItemLocation? location;

  bool get isLost => type == typeLost;
  bool get isFound => type == typeFound;
  bool get isOpen => status == statusOpen;
  bool get isClaimed => status == statusClaimed;
  bool get isResolved => status == statusResolved;
  bool get isArchived => status == statusArchived;

  /// True when an item owner is permitted to delete this post (no pending
  /// claims, no approved claims, no unresolved handovers, and still open).
  bool get canOwnerDelete =>
      isOpen &&
      activeClaimCount == 0 &&
      approvedClaimCount == 0 &&
      approvedUnconfirmedCount == 0;

  /// Returns true when [url] is a safe client-compressed image data URI
  /// (`jpeg`, `png`, or `webp` base64) rather than an arbitrary external link.
  static bool isAllowedImageDataUri(String? url) {
    final trimmed = url?.trim();
    if (trimmed == null || trimmed.isEmpty) return false;
    if (trimmed.length > 200000) return false;
    return (trimmed.length > 23 &&
            trimmed.startsWith('data:image/jpeg;base64,')) ||
        (trimmed.length > 22 && trimmed.startsWith('data:image/png;base64,')) ||
        (trimmed.length > 23 && trimmed.startsWith('data:image/webp;base64,'));
  }

  /// Creates a [LostFoundItem] from a Cloud Firestore document snapshot.
  factory LostFoundItem.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    final data = snapshot.data() ?? <String, dynamic>{};
    return LostFoundItem.fromMap(data, id: snapshot.id);
  }

  /// Creates a [LostFoundItem] from a raw map and document [id].
  factory LostFoundItem.fromMap(
    Map<String, dynamic> data, {
    required String id,
  }) {
    final rawType = (data['type'] as String? ?? typeLost).trim().toLowerCase();
    final normalizedType = types.contains(rawType) ? rawType : typeLost;

    final rawStatus = (data['status'] as String? ?? statusOpen)
        .trim()
        .toLowerCase();
    final normalizedStatus = statuses.contains(rawStatus)
        ? rawStatus
        : statusOpen;

    final rawCategory = (data['category'] as String? ?? '').trim();
    final normalizedCategory = categories.contains(rawCategory)
        ? rawCategory
        : 'Other';

    final rawLocation = (data['campusLocation'] as String? ?? '').trim();
    final normalizedLocation = campusLocations.contains(rawLocation)
        ? rawLocation
        : 'Outside of University';

    return LostFoundItem(
      id: _nonEmptyOrNull(data['id'] as String?) ?? id,
      type: normalizedType,
      title: (data['title'] as String? ?? '').trim(),
      description: (data['description'] as String? ?? '').trim(),
      category: normalizedCategory,
      campusLocation: normalizedLocation,
      incidentDate: _parseTimestamp(data['incidentDate']) ?? DateTime.now(),
      createdAt: _parseTimestamp(data['createdAt']),
      updatedAt: _parseTimestamp(data['updatedAt']),
      imageUrl: _nonEmptyOrNull(data['imageUrl'] as String?),
      status: normalizedStatus,
      postedByUid: (data['postedByUid'] as String? ?? '').trim(),
      postedByName: (data['postedByName'] as String? ?? '').trim(),
      postedByEmail: (data['postedByEmail'] as String? ?? '')
          .trim()
          .toLowerCase(),
      hasVerificationQuestion: data['hasVerificationQuestion'] == true,
      isPhotoSensitive: data['isPhotoSensitive'] == true,
      isPriority: data['isPriority'] == true,
      posterPoints: (data['posterPoints'] as num?)?.toInt() ?? 0,
      archivedAt: _parseTimestamp(data['archivedAt']),
      activeClaimCount: _parseNonNegativeInt(data['activeClaimCount']),
      approvedClaimCount: _parseNonNegativeInt(data['approvedClaimCount']),
      approvedUnconfirmedCount: _parseNonNegativeInt(
        data['approvedUnconfirmedCount'],
      ),
      lastClaimId: _nonEmptyOrNull(data['lastClaimId'] as String?),
      location: ItemLocation.fromMap(data['location']),
    );
  }

  /// Serializes this item to a Firestore-ready map.
  ///
  /// Uses `FieldValue.serverTimestamp()` for `updatedAt` and, unless
  /// [preserveCreatedAt] is `true` with an existing [createdAt], for `createdAt`.
  Map<String, dynamic> toFirestore({bool preserveCreatedAt = false}) {
    final sanitizedImageUrl = isAllowedImageDataUri(imageUrl)
        ? imageUrl!.trim()
        : null;
    final map = <String, dynamic>{
      'id': id,
      'type': type,
      'title': title.trim(),
      'description': description.trim(),
      'category': category,
      'campusLocation': campusLocation,
      'incidentDate': Timestamp.fromDate(incidentDate),
      'createdAt': preserveCreatedAt && createdAt != null
          ? Timestamp.fromDate(createdAt!)
          : FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      'imageUrl': sanitizedImageUrl,
      'status': status,
      'postedByUid': postedByUid,
      'postedByName': postedByName.trim(),
      'postedByEmail': postedByEmail.trim().toLowerCase(),
      'hasVerificationQuestion': hasVerificationQuestion,
      'isPhotoSensitive': isPhotoSensitive,
      'isPriority': isPriority,
      'posterPoints': posterPoints,
      'archivedAt': archivedAt != null ? Timestamp.fromDate(archivedAt!) : null,
      'activeClaimCount': activeClaimCount,
      'approvedClaimCount': approvedClaimCount,
      'approvedUnconfirmedCount': approvedUnconfirmedCount,
      'lastClaimId': _nonEmptyOrNull(lastClaimId),
    };
    // Omit `location` when absent so reports without a map pin keep the exact
    // same Firestore schema and remain compatible with existing rules.
    if (location != null && location!.isValid) {
      map['location'] = location!.toFirestore();
    }
    return map;
  }

  /// Returns a copy of this item with the provided fields updated.
  LostFoundItem copyWith({
    String? id,
    String? type,
    String? title,
    String? description,
    String? category,
    String? campusLocation,
    DateTime? incidentDate,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? imageUrl,
    bool clearImageUrl = false,
    String? status,
    String? postedByUid,
    String? postedByName,
    String? postedByEmail,
    bool? hasVerificationQuestion,
    bool? isPhotoSensitive,
    bool? isPriority,
    int? posterPoints,
    DateTime? archivedAt,
    bool clearArchivedAt = false,
    int? activeClaimCount,
    int? approvedClaimCount,
    int? approvedUnconfirmedCount,
    String? lastClaimId,
    bool clearLastClaimId = false,
    ItemLocation? location,
    bool clearLocation = false,
  }) {
    return LostFoundItem(
      id: id ?? this.id,
      type: type ?? this.type,
      title: title ?? this.title,
      description: description ?? this.description,
      category: category ?? this.category,
      campusLocation: campusLocation ?? this.campusLocation,
      incidentDate: incidentDate ?? this.incidentDate,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      imageUrl: clearImageUrl ? null : (imageUrl ?? this.imageUrl),
      status: status ?? this.status,
      postedByUid: postedByUid ?? this.postedByUid,
      postedByName: postedByName ?? this.postedByName,
      postedByEmail: postedByEmail ?? this.postedByEmail,
      hasVerificationQuestion:
          hasVerificationQuestion ?? this.hasVerificationQuestion,
      isPhotoSensitive: isPhotoSensitive ?? this.isPhotoSensitive,
      isPriority: isPriority ?? this.isPriority,
      posterPoints: posterPoints ?? this.posterPoints,
      archivedAt: clearArchivedAt ? null : (archivedAt ?? this.archivedAt),
      activeClaimCount: activeClaimCount ?? this.activeClaimCount,
      approvedClaimCount: approvedClaimCount ?? this.approvedClaimCount,
      approvedUnconfirmedCount:
          approvedUnconfirmedCount ?? this.approvedUnconfirmedCount,
      lastClaimId: clearLastClaimId ? null : (lastClaimId ?? this.lastClaimId),
      location: clearLocation ? null : (location ?? this.location),
    );
  }

  static int _parseNonNegativeInt(Object? value) {
    if (value is int && value >= 0) return value;
    if (value is num && value >= 0) return value.toInt();
    return 0;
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
