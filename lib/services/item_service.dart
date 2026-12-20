import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

import '../models/lost_found_item.dart';

/// Page of items returned by cursor-based pagination in [ItemService.fetchItemsPage].
class ItemPageResult {
  const ItemPageResult({
    required this.items,
    required this.lastDocument,
    required this.hasMore,
  });

  final List<LostFoundItem> items;
  final DocumentSnapshot<Map<String, dynamic>>? lastDocument;
  final bool hasMore;
}

/// Handles CRUD, pagination, EXIF-stripped image encoding, private verification
/// questions, and archiving for `items` in Firestore without Firebase Storage.
class ItemService {
  ItemService({
    FirebaseFirestore? firestore,
  }) : _firestoreOverride = firestore;

  /// Keep base64 data URIs under ~195 KB so the Firestore document stays below 1 MB.
  static const int maxDataUriLength = 195000;

  /// Reject raw uploads larger than 10 MB before decoding client-side.
  static const int maxRawImageBytes = 10 * 1024 * 1024;

  /// Default page size for paginated feed queries.
  static const int defaultPageSize = 20;

  static const Set<String> _supportedImageExtensions = <String>{
    'jpg',
    'jpeg',
    'png',
    'webp',
  };

  final FirebaseFirestore? _firestoreOverride;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _itemsCollection =>
      _firestore.collection('items');

  /// Streams lost & found items ordered by `createdAt` descending.
  ///
  /// Optional [type], [category], and [location] filters narrow the Firestore
  /// query when provided.
  Stream<List<LostFoundItem>> streamItems({
    String? type,
    String? category,
    String? location,
  }) {
    Query<Map<String, dynamic>> query = _itemsCollection;

    if (type != null && type.trim().isNotEmpty) {
      query = query.where('type', isEqualTo: type.trim());
    }
    if (category != null && category.trim().isNotEmpty) {
      query = query.where('category', isEqualTo: category.trim());
    }
    if (location != null && location.trim().isNotEmpty) {
      query = query.where('campusLocation', isEqualTo: location.trim());
    }

    query = query.orderBy('createdAt', descending: true);

    return query.snapshots().map((snapshot) {
      final items = snapshot.docs.map(LostFoundItem.fromFirestore).toList();
      sortItemsForFeed(items);
      return items;
    });
  }

  /// Sorts items so `isPriority` items come first, then Lost items with
  /// `posterPoints >= 50` tier, then `createdAt` descending.
  static void sortItemsForFeed(List<LostFoundItem> items) {
    items.sort((a, b) {
      if (a.isPriority != b.isPriority) {
        return a.isPriority ? -1 : 1;
      }
      if (a.isLost && b.isLost) {
        final aHelper = a.posterPoints >= 50;
        final bHelper = b.posterPoints >= 50;
        if (aHelper != bHelper) {
          return aHelper ? -1 : 1;
        }
      }
      final aTime = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bTime = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bTime.compareTo(aTime);
    });
  }

  /// Fetches a paginated slice of items using Firestore cursors (`startAfterDocument`).
  Future<ItemPageResult> fetchItemsPage({
    String? type,
    String? category,
    String? location,
    String? status,
    int limit = defaultPageSize,
    DocumentSnapshot<Map<String, dynamic>>? startAfter,
    bool includeArchived = false,
  }) async {
    final safeLimit = limit.clamp(1, 50);
    Query<Map<String, dynamic>> query = _itemsCollection;

    if (type != null && type.trim().isNotEmpty) {
      query = query.where('type', isEqualTo: type.trim());
    }
    if (category != null && category.trim().isNotEmpty) {
      query = query.where('category', isEqualTo: category.trim());
    }
    if (location != null && location.trim().isNotEmpty) {
      query = query.where('campusLocation', isEqualTo: location.trim());
    }
    if (status != null && status.trim().isNotEmpty) {
      query = query.where('status', isEqualTo: status.trim());
    }

    query = query.orderBy('createdAt', descending: true);
    if (startAfter != null) {
      query = query.startAfterDocument(startAfter);
    }

    // Fetch one extra record to accurately detect whether more pages exist.
    final snapshot = await query.limit(safeLimit + 1).get();
    final hasMore = snapshot.docs.length > safeLimit;
    final pageDocs = hasMore
        ? snapshot.docs.sublist(0, safeLimit)
        : snapshot.docs;

    final items = pageDocs
        .map(LostFoundItem.fromFirestore)
        .where((item) => includeArchived || !item.isArchived)
        .toList();
    sortItemsForFeed(items);

    return ItemPageResult(
      items: items,
      lastDocument: pageDocs.isNotEmpty ? pageDocs.last : startAfter,
      hasMore: hasMore,
    );
  }

  /// Fetches matching opposite-type candidate items for AI matching,
  /// prioritizing the same category first so relevant older items are not missed.
  Future<List<LostFoundItem>> fetchMatchCandidates({
    required LostFoundItem targetItem,
    int maxPerQuery = 30,
  }) async {
    final oppositeType = targetItem.isLost
        ? LostFoundItem.typeFound
        : LostFoundItem.typeLost;

    final seenIds = <String>{targetItem.id};
    final collected = <LostFoundItem>[];

    // 1. Prioritize same-category opposite-type items.
    final sameCategorySnap = await _itemsCollection
        .where('type', isEqualTo: oppositeType)
        .where('category', isEqualTo: targetItem.category)
        .orderBy('createdAt', descending: true)
        .limit(maxPerQuery)
        .get();

    for (final doc in sameCategorySnap.docs) {
      final item = LostFoundItem.fromFirestore(doc);
      if (!seenIds.contains(item.id) && !item.isResolved && !item.isArchived) {
        seenIds.add(item.id);
        collected.add(item);
      }
    }

    // 2. If fewer than 15 active same-category items exist, broaden to other
    //    active opposite-type reports (handles mis-categorized posts).
    if (collected.length < 15) {
      final broaderSnap = await _itemsCollection
          .where('type', isEqualTo: oppositeType)
          .orderBy('createdAt', descending: true)
          .limit(maxPerQuery)
          .get();

      for (final doc in broaderSnap.docs) {
        final item = LostFoundItem.fromFirestore(doc);
        if (!seenIds.contains(item.id) && !item.isResolved && !item.isArchived) {
          seenIds.add(item.id);
          collected.add(item);
        }
      }
    }

    return collected;
  }

  /// Creates a new item document in `items` and optionally stores a private
  /// verification question/answer outside the public item document.
  Future<LostFoundItem> createItem(
    LostFoundItem item, {
    XFile? imageFile,
    String? verificationQuestion,
    String? verificationAnswer,
  }) async {
    final docRef = item.id.trim().isNotEmpty
        ? _itemsCollection.doc(item.id.trim())
        : _itemsCollection.doc();

    String? imageUrl = _validateOrRejectImageUrl(item.imageUrl);

    if (imageFile != null) {
      _validateImageFileName(imageFile.name);
      final bytes = await imageFile.readAsBytes();
      if (bytes.length > maxRawImageBytes) {
        throw const FormatException(
          'Selected image is too large. Please choose an image under 10 MB.',
        );
      }
      imageUrl = encodeImageBytesToDataUri(bytes);
    }

    final cleanQuestion = _nonEmptyOrNull(verificationQuestion);
    final cleanAnswer = _nonEmptyOrNull(verificationAnswer);
    final hasQuestion = cleanQuestion != null;

    final itemToSave = item.copyWith(
      id: docRef.id,
      imageUrl: imageUrl,
      clearImageUrl: imageUrl == null,
      status: LostFoundItem.statusOpen,
      hasVerificationQuestion: hasQuestion,
    );

    if (hasQuestion) {
      final batch = _firestore.batch();
      batch.set(docRef, itemToSave.toFirestore());
      batch.set(docRef.collection('private').doc('question'), <String, dynamic>{
        'itemId': docRef.id,
        'posterUid': itemToSave.postedByUid,
        'question': cleanQuestion,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (cleanAnswer != null) {
        batch.set(docRef.collection('private').doc('answer'), <String, dynamic>{
          'itemId': docRef.id,
          'posterUid': itemToSave.postedByUid,
          'answer': cleanAnswer,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      await batch.commit();
    } else {
      await docRef.set(itemToSave.toFirestore());
    }

    return itemToSave;
  }

  /// Updates mutable fields of an existing item owned by the signed-in user.
  ///
  /// Ownership fields (`postedByUid`, `postedByEmail`, `postedByName`), `type`,
  /// `id`, and `createdAt` are never modified.
  Future<LostFoundItem> updateItem(
    LostFoundItem item, {
    XFile? imageFile,
    bool clearImage = false,
    String? verificationQuestion,
    String? verificationAnswer,
    bool updateVerification = false,
    bool updateLocation = false,
  }) async {
    final docRef = _itemsCollection.doc(item.id.trim());

    String? resolvedImageUrl;
    if (clearImage) {
      resolvedImageUrl = null;
    } else if (imageFile != null) {
      _validateImageFileName(imageFile.name);
      final bytes = await imageFile.readAsBytes();
      if (bytes.length > maxRawImageBytes) {
        throw const FormatException(
          'Selected image is too large. Please choose an image under 10 MB.',
        );
      }
      resolvedImageUrl = encodeImageBytesToDataUri(bytes);
    } else {
      resolvedImageUrl = _validateOrRejectImageUrl(item.imageUrl);
    }

    final cleanQuestion = _nonEmptyOrNull(verificationQuestion);
    final cleanAnswer = _nonEmptyOrNull(verificationAnswer);
    final bool hasQuestion = updateVerification
        ? cleanQuestion != null
        : item.hasVerificationQuestion;

    final updates = <String, dynamic>{
      'title': item.title.trim(),
      'description': item.description.trim(),
      'category': item.category,
      'campusLocation': item.campusLocation,
      'incidentDate': Timestamp.fromDate(item.incidentDate),
      'imageUrl': resolvedImageUrl,
      'hasVerificationQuestion': hasQuestion,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (updateLocation) {
      updates['location'] = (item.location != null && item.location!.isValid)
          ? item.location!.toFirestore()
          : null;
    }

    if (!updateVerification) {
      await docRef.update(updates);
    } else {
      final batch = _firestore.batch();
      batch.update(docRef, updates);
      final questionRef = docRef.collection('private').doc('question');
      final answerRef = docRef.collection('private').doc('answer');

      if (cleanQuestion != null) {
        batch.set(questionRef, <String, dynamic>{
          'itemId': item.id.trim(),
          'posterUid': item.postedByUid,
          'question': cleanQuestion,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        if (cleanAnswer != null) {
          batch.set(answerRef, <String, dynamic>{
            'itemId': item.id.trim(),
            'posterUid': item.postedByUid,
            'answer': cleanAnswer,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      } else {
        batch.delete(questionRef);
        batch.delete(answerRef);
      }
      await batch.commit();
    }

    return item.copyWith(
      imageUrl: resolvedImageUrl,
      clearImageUrl: resolvedImageUrl == null,
      hasVerificationQuestion: hasQuestion,
      updatedAt: DateTime.now(),
    );
  }

  /// Reads the private verification question prompt for [itemId].
  /// Stored outside the public item document so it never appears in list queries.
  Future<String?> getVerificationQuestion(String itemId) async {
    final doc = await _itemsCollection
        .doc(itemId.trim())
        .collection('private')
        .doc('question')
        .get();
    if (!doc.exists) return null;
    return _nonEmptyOrNull(doc.data()?['question'] as String?);
  }

  /// Reads the owner's expected private verification answer for [itemId].
  /// Firestore rules permit ONLY the item owner or staff to read this document.
  Future<String?> getVerificationAnswer(String itemId) async {
    final doc = await _itemsCollection
        .doc(itemId.trim())
        .collection('private')
        .doc('answer')
        .get();
    if (!doc.exists) return null;
    return _nonEmptyOrNull(doc.data()?['answer'] as String?);
  }

  /// Compresses raw image [bytes] into a JPEG `data:image/jpeg;base64,...` URI
  /// under [maxDataUriLength] characters with orientation baked and EXIF metadata
  /// (including GPS coordinates) stripped.
  static String encodeImageBytesToDataUri(Uint8List bytes) {
    if (bytes.length > maxRawImageBytes) {
      throw const FormatException(
        'Selected image is too large. Please choose an image under 10 MB.',
      );
    }

    final decoded = img.decodeImage(bytes);
    if (decoded == null) {
      throw const FormatException('Unsupported or corrupted image file.');
    }

    final clean = img.bakeOrientation(decoded);
    clean.exif = img.ExifData();

    const attempts = <(int maxDim, int quality)>[
      (800, 76),
      (640, 66),
      (520, 56),
      (400, 48),
    ];

    for (final (maxDim, quality) in attempts) {
      final resized = _resizeWithin(clean, maxDim);
      final jpgBytes = img.encodeJpg(resized, quality: quality);
      final dataUri = 'data:image/jpeg;base64,${base64Encode(jpgBytes)}';
      if (dataUri.length <= maxDataUriLength) {
        return dataUri;
      }
    }

    // Final aggressive pass if the image is unusually noisy.
    final smallest = _resizeWithin(clean, 320);
    final jpgBytes = img.encodeJpg(smallest, quality: 38);
    return 'data:image/jpeg;base64,${base64Encode(jpgBytes)}';
  }

  static img.Image _resizeWithin(img.Image source, int maxDimension) {
    if (source.width <= maxDimension && source.height <= maxDimension) {
      return source;
    }
    if (source.width >= source.height) {
      return img.copyResize(source, width: maxDimension);
    }
    return img.copyResize(source, height: maxDimension);
  }

  static void _validateImageFileName(String fileName) {
    final lower = fileName.trim().toLowerCase();
    final dotIndex = lower.lastIndexOf('.');
    if (dotIndex == -1 || dotIndex == lower.length - 1) {
      return; // Some web/camera blobs omit extensions; bytes are validated by decodeImage.
    }
    final ext = lower.substring(dotIndex + 1);
    if (!_supportedImageExtensions.contains(ext)) {
      throw const FormatException(
        'Unsupported image format. Please choose a JPG, PNG, or WebP image.',
      );
    }
  }

  static String? _validateOrRejectImageUrl(String? rawUrl) {
    final trimmed = rawUrl?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return null;
    }
    if (!LostFoundItem.isAllowedImageDataUri(trimmed)) {
      throw const FormatException(
        'External image URLs are not allowed. Please upload a photo using the image picker.',
      );
    }
    return trimmed;
  }

  /// Updates an item's [status] (`'open'`, `'claimed'`, `'resolved'`, or `'archived'`)
  /// and refreshes `updatedAt` with a server timestamp.
  Future<void> updateItemStatus(String itemId, String status) async {
    if (!LostFoundItem.statuses.contains(status)) {
      throw ArgumentError.value(status, 'status', 'Unsupported item status.');
    }

    final updates = <String, dynamic>{
      'status': status,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (status == LostFoundItem.statusArchived) {
      updates['archivedAt'] = FieldValue.serverTimestamp();
    }

    await _itemsCollection.doc(itemId).update(updates);
  }

  /// Archives items older than [olderThanDays] that have no unresolved claims.
  ///
  /// Intended for authorized `moderator`/`admin` users; Firestore rules block
  /// regular students from archiving items. Returns the count of archived items.
  Future<int> archiveStaleItems({int olderThanDays = 90}) async {
    final cutoff = Timestamp.fromDate(
      DateTime.now().subtract(Duration(days: olderThanDays)),
    );

    final oldItemsSnap = await _itemsCollection
        .where('createdAt', isLessThan: cutoff)
        .get();

    if (oldItemsSnap.docs.isEmpty) {
      return 0;
    }

    final pendingClaimsSnap = await _firestore
        .collection('claims')
        .where('status', isEqualTo: 'pending')
        .get();

    final itemsWithPendingClaims = pendingClaimsSnap.docs
        .map((doc) => (doc.data()['itemId'] as String? ?? '').trim())
        .where((id) => id.isNotEmpty)
        .toSet();

    final batch = _firestore.batch();
    var archivedCount = 0;

    for (final doc in oldItemsSnap.docs) {
      final status = (doc.data()['status'] as String? ?? '').trim();
      if (status == LostFoundItem.statusArchived ||
          status == LostFoundItem.statusClaimed) {
        continue;
      }
      if (itemsWithPendingClaims.contains(doc.id)) {
        continue;
      }
      batch.update(doc.reference, <String, dynamic>{
        'status': LostFoundItem.statusArchived,
        'archivedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      archivedCount += 1;
    }

    if (archivedCount > 0) {
      await batch.commit();
    }
    return archivedCount;
  }

  /// Deletes an item document from `items`.
  Future<void> deleteItem(String itemId) async {
    await _itemsCollection.doc(itemId).delete();
  }

  static String? _nonEmptyOrNull(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return null;
    }
    return trimmed;
  }
}
