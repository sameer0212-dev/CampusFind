import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/item_claim.dart';
import '../models/lost_found_item.dart';

/// Thrown when a user attempts to submit another claim on an item they already
/// claimed (including pending, approved, rejected, or withdrawn claims).
class DuplicateClaimException implements Exception {
  const DuplicateClaimException([
    this.message = 'You have already submitted a claim for this item.',
  ]);

  final String message;

  @override
  String toString() => message;
}

/// Thrown for user-facing claim workflow errors without exposing raw Firebase errors.
class ClaimOperationException implements Exception {
  const ClaimOperationException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Handles `claims` and `handover_codes` in Firestore.
class ClaimService {
  ClaimService({FirebaseFirestore? firestore}) : _firestoreOverride = firestore;

  static const String _handoverAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  static const int _handoverCodeLength = 8;

  final FirebaseFirestore? _firestoreOverride;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _claimsCollection =>
      _firestore.collection('claims');

  CollectionReference<Map<String, dynamic>> get _itemsCollection =>
      _firestore.collection('items');

  CollectionReference<Map<String, dynamic>> get _handoverCodesCollection =>
      _firestore.collection('handover_codes');

  /// Generates a cryptographically secure, unpredictable handover code.
  static String generateHandoverCode({int length = _handoverCodeLength}) {
    final rng = Random.secure();
    final buffer = StringBuffer();
    for (var i = 0; i < length; i++) {
      buffer.write(_handoverAlphabet[rng.nextInt(_handoverAlphabet.length)]);
    }
    return buffer.toString();
  }

  /// Submits a new ownership/handover claim using a deterministic document ID
  /// (`${itemId}_${claimantUid}`) so each student can only claim an item once.
  Future<ItemClaim> submitClaim(ItemClaim claim) async {
    final itemId = claim.itemId.trim();
    final claimantUid = claim.claimantUid.trim();

    if (claimantUid.isEmpty || itemId.isEmpty) {
      throw const ClaimOperationException(
        'Unable to submit claim. Please sign in and try again.',
      );
    }
    if (claimantUid == claim.posterUid.trim()) {
      throw const ClaimOperationException(
        'You cannot submit a claim on your own post.',
      );
    }
    if (claim.verificationDetails.trim().length < 10) {
      throw const ClaimOperationException(
        'Verification details must be at least 10 characters long.',
      );
    }
    if (claim.verificationDetails.trim().length > 1000) {
      throw const ClaimOperationException(
        'Verification details must be 1,000 characters or fewer.',
      );
    }

    final claimRef = _claimsCollection.doc('${itemId}_$claimantUid');
    final itemRef = _itemsCollection.doc(itemId);

    try {
      final existingClaimSnap = await claimRef.get();
      if (existingClaimSnap.exists) {
        final existingStatus =
            (existingClaimSnap.data()?['status'] as String? ?? '').trim();
        throw DuplicateClaimException(_duplicateMessage(existingStatus));
      }

      final itemSnap = await itemRef.get();
      if (!itemSnap.exists) {
        throw const ClaimOperationException(
          'This item report is no longer available.',
        );
      }

      final itemData = itemSnap.data() ?? <String, dynamic>{};
      final actualPosterUid = (itemData['postedByUid'] as String? ?? '').trim();
      final actualItemType = (itemData['type'] as String? ?? '').trim();
      final actualStatus = (itemData['status'] as String? ?? '').trim();

      if (actualPosterUid.isEmpty || actualPosterUid == claimantUid) {
        throw const ClaimOperationException(
          'You cannot submit a claim on your own post.',
        );
      }
      if (actualStatus != LostFoundItem.statusOpen &&
          actualStatus != LostFoundItem.statusClaimed) {
        throw const ClaimOperationException(
          'This item is no longer accepting new claims.',
        );
      }

      final claimToSave = claim.copyWith(
        id: claimRef.id,
        itemId: itemId,
        itemType: actualItemType.isNotEmpty ? actualItemType : claim.itemType,
        posterUid: actualPosterUid,
        claimantUid: claimantUid,
        status: ItemClaim.statusPending,
        clearReviewerNote: true,
        handoverConfirmed: false,
        clearHandoverConfirmedAt: true,
        clearEnteredHandoverCode: true,
      );

      final currentActive = _countOrZero(itemData, 'activeClaimCount');
      final handoverRef = _handoverCodesCollection.doc(claimRef.id);

      // Option A: Claimant generates their own cryptographically secure 8-char
      // handover code at claim submission time. The poster never creates or
      // has read permission on handover_codes/{claimId}, so only the claimant
      // can reveal it in person at pickup.
      final batch = _firestore.batch();
      batch.set(claimRef, claimToSave.toFirestore());
      batch.set(handoverRef, <String, dynamic>{
        'claimId': claimRef.id,
        'itemId': itemId,
        'posterUid': actualPosterUid,
        'claimantUid': claimantUid,
        'code': generateHandoverCode(),
        'createdAt': FieldValue.serverTimestamp(),
      });
      batch.update(itemRef, <String, dynamic>{
        'status': LostFoundItem.statusClaimed,
        'activeClaimCount': currentActive + 1,
        'lastClaimId': claimRef.id,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      await batch.commit();

      return claimToSave;
    } on DuplicateClaimException {
      rethrow;
    } on ClaimOperationException {
      rethrow;
    } on FirebaseException catch (e) {
      throw _mapFirebaseException(
        e,
        alreadyExistsMessage:
            'You have already submitted a claim for this item.',
        fallbackMessage:
            'Could not submit your claim right now. Please try again.',
      );
    }
  }

  /// Withdraws a student's own pending claim without allowing decided claims
  /// to be withdrawn.
  Future<void> withdrawClaim({
    required String claimId,
    required String claimantUid,
  }) async {
    final normalizedClaimId = claimId.trim();
    final normalizedUid = claimantUid.trim();
    if (normalizedClaimId.isEmpty || normalizedUid.isEmpty) {
      throw const ClaimOperationException('Unable to withdraw this claim.');
    }

    final claimRef = _claimsCollection.doc(normalizedClaimId);

    try {
      final snap = await claimRef.get();
      if (!snap.exists) {
        throw const ClaimOperationException('This claim could not be found.');
      }

      final data = snap.data() ?? <String, dynamic>{};
      if ((data['claimantUid'] as String? ?? '').trim() != normalizedUid) {
        throw const ClaimOperationException(
          'You can only withdraw your own claim.',
        );
      }
      if ((data['status'] as String? ?? '').trim() != ItemClaim.statusPending) {
        throw const ClaimOperationException(
          'Only pending claims can be withdrawn.',
        );
      }

      final itemId = (data['itemId'] as String? ?? '').trim();
      final itemRef = _itemsCollection.doc(itemId);
      final itemSnap = await itemRef.get();
      if (!itemSnap.exists) {
        throw const ClaimOperationException(
          'The parent item for this claim could not be found.',
        );
      }

      final itemData = itemSnap.data() ?? <String, dynamic>{};
      final currentActive = _countOrZero(itemData, 'activeClaimCount');
      final nextActive = currentActive > 0 ? currentActive - 1 : 0;
      final currentStatus = (itemData['status'] as String? ?? '').trim();
      final nextStatus =
          (nextActive == 0 && currentStatus == LostFoundItem.statusClaimed)
          ? LostFoundItem.statusOpen
          : currentStatus;

      final batch = _firestore.batch();
      batch.update(claimRef, <String, dynamic>{
        'status': ItemClaim.statusWithdrawn,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      batch.update(itemRef, <String, dynamic>{
        'status': nextStatus,
        'activeClaimCount': nextActive,
        'lastClaimId': normalizedClaimId,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      await batch.commit();
    } on ClaimOperationException {
      rethrow;
    } on FirebaseException catch (e) {
      throw _mapFirebaseException(
        e,
        fallbackMessage:
            'Could not withdraw your claim right now. Please try again.',
      );
    }
  }

  /// Streams claims for [itemId] ordered by `createdAt` descending.
  ///
  /// When [posterUid] is provided (e.g., for the item's student poster), the
  /// query filters on `posterUid` to satisfy Firestore security rules without
  /// requiring moderator/admin role or composite indexes.
  Stream<List<ItemClaim>> streamClaimsForItem(
    String itemId, {
    String? posterUid,
  }) {
    final normalizedItemId = itemId.trim();
    if (posterUid != null && posterUid.trim().isNotEmpty) {
      return _claimsCollection
          .where('posterUid', isEqualTo: posterUid.trim())
          .snapshots()
          .map((snapshot) {
            final claims = snapshot.docs
                .map(ItemClaim.fromFirestore)
                .where((claim) => claim.itemId == normalizedItemId)
                .toList();
            return _sortDescending(claims);
          });
    }

    return _claimsCollection
        .where('itemId', isEqualTo: normalizedItemId)
        .snapshots()
        .map((snapshot) {
          final claims = snapshot.docs.map(ItemClaim.fromFirestore).toList();
          return _sortDescending(claims);
        });
  }

  /// Streams claims submitted by [uid] ordered by `createdAt` descending.
  Stream<List<ItemClaim>> streamMyClaims(String uid) {
    return _claimsCollection
        .where('claimantUid', isEqualTo: uid.trim())
        .snapshots()
        .map((snapshot) {
          final claims = snapshot.docs.map(ItemClaim.fromFirestore).toList();
          return _sortDescending(claims);
        });
  }

  /// Streams claims on posts created by [posterUid] ordered by `createdAt` descending.
  Stream<List<ItemClaim>> streamClaimsForPoster(String posterUid) {
    return _claimsCollection
        .where('posterUid', isEqualTo: posterUid.trim())
        .snapshots()
        .map((snapshot) {
          final claims = snapshot.docs.map(ItemClaim.fromFirestore).toList();
          return _sortDescending(claims);
        });
  }

  /// Streams all claims across campus ordered by `createdAt` descending.
  Stream<List<ItemClaim>> streamAllClaims() {
    return _claimsCollection
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map(ItemClaim.fromFirestore).toList());
  }

  /// Approves or rejects a pending claim.
  ///
  /// Approving marks the item `resolved`, increments `approvedClaimCount` and
  /// `approvedUnconfirmedCount`, clears `activeClaimCount`, and auto-rejects
  /// any other pending claims on the same item. The handover verification code
  /// already exists (generated by the claimant when submitting the claim).
  Future<void> reviewClaim({
    required String claimId,
    required String itemId,
    required String decision,
    String? reviewerNote,
  }) async {
    if (decision != ItemClaim.statusApproved &&
        decision != ItemClaim.statusRejected) {
      throw const ClaimOperationException(
        'Decision must be either approved or rejected.',
      );
    }

    final normalizedClaimId = claimId.trim();
    final normalizedItemId = itemId.trim();
    final claimRef = _claimsCollection.doc(normalizedClaimId);

    try {
      final claimSnap = await claimRef.get();
      if (!claimSnap.exists) {
        throw const ClaimOperationException('This claim could not be found.');
      }

      final claimData = claimSnap.data() ?? <String, dynamic>{};
      final currentStatus = (claimData['status'] as String? ?? '').trim();
      if (currentStatus != ItemClaim.statusPending) {
        throw const ClaimOperationException(
          'This claim has already been decided and cannot be changed.',
        );
      }

      final posterUid = (claimData['posterUid'] as String? ?? '').trim();

      // Query sibling claims using posterUid when available so non-staff item
      // posters pass Firestore security rules without composite indexes.
      final QuerySnapshot<Map<String, dynamic>> siblingSnapshot =
          posterUid.isNotEmpty
          ? await _claimsCollection
                .where('posterUid', isEqualTo: posterUid)
                .get()
          : await _claimsCollection
                .where('itemId', isEqualTo: normalizedItemId)
                .get();

      final otherPendingDocs = siblingSnapshot.docs.where((doc) {
        final data = doc.data();
        return doc.id != normalizedClaimId &&
            data['itemId'] == normalizedItemId &&
            data['status'] == ItemClaim.statusPending;
      }).toList();

      final itemRef = _itemsCollection.doc(normalizedItemId);
      final itemSnap = await itemRef.get();
      if (!itemSnap.exists) {
        throw const ClaimOperationException(
          'The parent item for this claim could not be found.',
        );
      }
      final itemData = itemSnap.data() ?? <String, dynamic>{};
      final currentActive = _countOrZero(itemData, 'activeClaimCount');
      final currentApproved = _countOrZero(itemData, 'approvedClaimCount');
      final currentUnconfirmed = _countOrZero(
        itemData,
        'approvedUnconfirmedCount',
      );
      final currentItemStatus = (itemData['status'] as String? ?? '').trim();

      final batch = _firestore.batch();
      final claimUpdates = <String, dynamic>{
        'status': decision,
        'reviewerNote': _nonEmptyOrNull(reviewerNote),
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (decision == ItemClaim.statusApproved) {
        claimUpdates['handoverConfirmed'] = false;
      }
      batch.update(claimRef, claimUpdates);

      if (decision == ItemClaim.statusApproved) {
        // Handover code is already created by the claimant during submitClaim
        // so the approving poster never generates or knows it.
        batch.update(itemRef, <String, dynamic>{
          'status': LostFoundItem.statusResolved,
          'activeClaimCount': 0,
          'approvedClaimCount': currentApproved + 1,
          'approvedUnconfirmedCount': currentUnconfirmed + 1,
          'lastClaimId': normalizedClaimId,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        for (final otherDoc in otherPendingDocs) {
          batch.update(otherDoc.reference, <String, dynamic>{
            'status': ItemClaim.statusRejected,
            'reviewerNote': 'Another claim was approved for this item.',
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      } else {
        final nextActive = currentActive > 0 ? currentActive - 1 : 0;
        final nextStatus =
            (nextActive == 0 &&
                currentItemStatus == LostFoundItem.statusClaimed)
            ? LostFoundItem.statusOpen
            : currentItemStatus;

        batch.update(itemRef, <String, dynamic>{
          'status': nextStatus,
          'activeClaimCount': nextActive,
          'lastClaimId': normalizedClaimId,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      await batch.commit();
    } on ClaimOperationException {
      rethrow;
    } on FirebaseException catch (e) {
      throw _mapFirebaseException(
        e,
        fallbackMessage: 'Could not review this claim. Please try again.',
      );
    }
  }

  /// Reads the handover confirmation code for an approved claim.
  /// Firestore rules allow ONLY the claimant or staff to read this document.
  Future<String?> getHandoverCode(String claimId) async {
    try {
      final snap = await _handoverCodesCollection.doc(claimId.trim()).get();
      if (!snap.exists) return null;
      return _nonEmptyOrNull(snap.data()?['code'] as String?);
    } on FirebaseException {
      return null;
    }
  }

  /// Confirms physical handover of an item for an approved claim using the
  /// claimant's secret handover code.
  ///
  /// The code is verified server-side by Firestore security rules against
  /// `handover_codes/{claimId}`. Duplicate confirmations are blocked.
  Future<void> confirmHandover({
    required String claimId,
    required String enteredCode,
  }) async {
    final normalizedCode = enteredCode.trim().toUpperCase();
    if (normalizedCode.length < 6) {
      throw const ClaimOperationException(
        'Please enter the full handover code shown on the claimant\'s screen.',
      );
    }

    final claimRef = _claimsCollection.doc(claimId.trim());

    try {
      final claimSnap = await claimRef.get();
      if (!claimSnap.exists) {
        throw const ClaimOperationException('This claim could not be found.');
      }
      final data = claimSnap.data() ?? <String, dynamic>{};
      if ((data['status'] as String? ?? '').trim() !=
          ItemClaim.statusApproved) {
        throw const ClaimOperationException(
          'Handover can only be confirmed for an approved claim.',
        );
      }
      if (data['handoverConfirmed'] == true) {
        throw const ClaimOperationException(
          'Handover has already been confirmed for this claim.',
        );
      }

      final itemId = (data['itemId'] as String? ?? '').trim();
      final itemRef = _itemsCollection.doc(itemId);
      final itemSnap = await itemRef.get();
      if (!itemSnap.exists) {
        throw const ClaimOperationException(
          'The parent item for this claim could not be found.',
        );
      }
      final currentUnconfirmed = _countOrZero(
        itemSnap.data() ?? <String, dynamic>{},
        'approvedUnconfirmedCount',
      );
      final nextUnconfirmed = currentUnconfirmed > 0
          ? currentUnconfirmed - 1
          : 0;

      final batch = _firestore.batch();
      batch.update(claimRef, <String, dynamic>{
        'handoverConfirmed': true,
        'enteredHandoverCode': normalizedCode,
        'handoverConfirmedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      batch.update(itemRef, <String, dynamic>{
        'approvedUnconfirmedCount': nextUnconfirmed,
        'lastClaimId': claimId.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      final itemData = itemSnap.data() ?? <String, dynamic>{};
      final itemType = (itemData['type'] as String? ?? '').trim();
      final finderUid = itemType == LostFoundItem.typeFound
          ? (data['posterUid'] as String? ?? '').trim()
          : (data['claimantUid'] as String? ?? '').trim();
      if (finderUid.isNotEmpty) {
        var bonus = 0;
        final createdAt = itemData['createdAt'];
        if (createdAt is Timestamp &&
            DateTime.now().difference(createdAt.toDate()).inHours <= 24) {
          bonus = 10;
        }
        batch.update(
          _firestore.collection('users').doc(finderUid),
          <String, dynamic>{
            'points': FieldValue.increment(50 + bonus),
            'returnedCount': FieldValue.increment(1),
          },
        );
      }

      await batch.commit();
    } on ClaimOperationException {
      rethrow;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        throw const ClaimOperationException(
          'Handover code did not match or you are not authorized to confirm this handover.',
        );
      }
      throw _mapFirebaseException(
        e,
        fallbackMessage: 'Could not confirm handover. Please try again.',
      );
    }
  }

  static String _duplicateMessage(String existingStatus) {
    return switch (existingStatus) {
      ItemClaim.statusPending =>
        'You already have a pending claim for this item.',
      ItemClaim.statusApproved =>
        'Your claim for this item has already been approved.',
      ItemClaim.statusRejected =>
        'Your previous claim for this item was rejected. You cannot submit another claim for this item.',
      ItemClaim.statusWithdrawn =>
        'You previously withdrew your claim for this item. Please contact campus staff if you need help.',
      _ => 'You have already submitted a claim for this item.',
    };
  }

  static Exception _mapFirebaseException(
    FirebaseException e, {
    String? alreadyExistsMessage,
    required String fallbackMessage,
  }) {
    if (e.code == 'already-exists') {
      return DuplicateClaimException(
        alreadyExistsMessage ?? 'You have already submitted a claim for this item.',
      );
    }
    if (e.code == 'permission-denied') {
      return const ClaimOperationException(
        'You do not have permission to perform this claim action.',
      );
    }
    if (e.code == 'unavailable') {
      return const ClaimOperationException(
        'Network unavailable. Please check your connection and try again.',
      );
    }
    return ClaimOperationException(fallbackMessage);
  }

  static List<ItemClaim> _sortDescending(List<ItemClaim> claims) {
    claims.sort((a, b) {
      final aTime =
          a.createdAt ?? a.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bTime =
          b.createdAt ?? b.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bTime.compareTo(aTime);
    });
    return claims;
  }

  static int _countOrZero(Map<String, dynamic> data, String field) {
    final value = data[field];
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
}
