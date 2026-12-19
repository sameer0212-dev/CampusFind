// ignore_for_file: subtype_of_sealed_class

import 'dart:async';

import 'package:campusfind/models/app_user.dart';
import 'package:campusfind/models/item_claim.dart';
import 'package:campusfind/models/lost_found_item.dart';
import 'package:campusfind/screens/item_detail_screen.dart';
import 'package:campusfind/screens/my_activity_screen.dart';
import 'package:campusfind/screens/staff_dashboard_screen.dart';
import 'package:campusfind/screens/student_home_screen.dart';
import 'package:campusfind/services/auth_service.dart';
import 'package:campusfind/services/claim_service.dart';
import 'package:campusfind/services/item_service.dart';
import 'package:campusfind/services/user_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

// In-memory Firestore fake used to test ClaimService without a live backend.

class _InMemoryFirestore extends Fake implements FirebaseFirestore {
  final Map<String, Map<String, Map<String, dynamic>>> _collections =
      <String, Map<String, Map<String, dynamic>>>{
        'items': <String, Map<String, dynamic>>{},
        'claims': <String, Map<String, dynamic>>{},
        'users': <String, Map<String, dynamic>>{},
      };

  final Map<String, StreamController<void>> _changeControllers =
      <String, StreamController<void>>{};

  int _autoIdCounter = 0;

  String nextId(String collection) {
    _autoIdCounter += 1;
    return '${collection}_auto_$_autoIdCounter';
  }

  Map<String, Map<String, dynamic>> storeFor(String name) =>
      _collections.putIfAbsent(name, () => <String, Map<String, dynamic>>{});

  StreamController<void> notifierFor(String name) => _changeControllers
      .putIfAbsent(name, () => StreamController<void>.broadcast());

  void notify(String name) {
    final controller = _changeControllers[name];
    if (controller != null && !controller.isClosed) {
      controller.add(null);
    }
  }

  @override
  CollectionReference<Map<String, dynamic>> collection(String collectionPath) {
    return _FakeCollectionReference(this, collectionPath);
  }

  @override
  WriteBatch batch() => _FakeWriteBatch();

  void dispose() {
    for (final controller in _changeControllers.values) {
      controller.close();
    }
  }
}

Map<String, dynamic> _materializeServerTimestamps(
  Map<String, dynamic> input,
  DateTime now,
) {
  final out = <String, dynamic>{};
  for (final entry in input.entries) {
    if (entry.value is FieldValue) {
      out[entry.key] = Timestamp.fromDate(now);
    } else {
      out[entry.key] = entry.value;
    }
  }
  return out;
}

class _FakeQuery extends Fake implements Query<Map<String, dynamic>> {
  _FakeQuery(
    this._db,
    this._collectionName, [
    this._filters = const <(String, Object?)>[],
    this._orderByField,
    this._descending = false,
  ]);

  final _InMemoryFirestore _db;
  final String _collectionName;
  final List<(String field, Object? value)> _filters;
  final String? _orderByField;
  final bool _descending;

  @override
  Query<Map<String, dynamic>> where(
    Object field, {
    Object? isEqualTo,
    Object? isNotEqualTo,
    Object? isLessThan,
    Object? isLessThanOrEqualTo,
    Object? isGreaterThan,
    Object? isGreaterThanOrEqualTo,
    Object? arrayContains,
    Iterable<Object?>? arrayContainsAny,
    Iterable<Object?>? whereIn,
    Iterable<Object?>? whereNotIn,
    bool? isNull,
  }) {
    return _FakeQuery(
      _db,
      _collectionName,
      <(String, Object?)>[
        ..._filters,
        (field as String, isEqualTo),
      ],
      _orderByField,
      _descending,
    );
  }

  @override
  Query<Map<String, dynamic>> orderBy(
    Object field, {
    bool descending = false,
  }) {
    return _FakeQuery(
      _db,
      _collectionName,
      _filters,
      field as String,
      descending,
    );
  }

  List<QueryDocumentSnapshot<Map<String, dynamic>>> _evaluate() {
    final store = _db.storeFor(_collectionName);
    final docs = store.entries
        .where((entry) {
          for (final (field, expected) in _filters) {
            if (entry.value[field] != expected) {
              return false;
            }
          }
          return true;
        })
        .map(
          (entry) => _FakeQueryDocumentSnapshot(
            _FakeDocumentReference(_db, _collectionName, entry.key),
            Map<String, dynamic>.from(entry.value),
          ),
        )
        .toList();

    if (_orderByField != null) {
      docs.sort((a, b) {
        final aVal = a.data()[_orderByField];
        final bVal = b.data()[_orderByField];
        if (aVal is Timestamp && bVal is Timestamp) {
          return _descending ? bVal.compareTo(aVal) : aVal.compareTo(bVal);
        }
        return 0;
      });
    }

    return docs;
  }

  @override
  Future<QuerySnapshot<Map<String, dynamic>>> get([GetOptions? options]) async {
    return _FakeQuerySnapshot(_evaluate());
  }

  @override
  Stream<QuerySnapshot<Map<String, dynamic>>> snapshots({
    bool includeMetadataChanges = false,
    ListenSource source = ListenSource.defaultSource,
  }) {
    late StreamController<QuerySnapshot<Map<String, dynamic>>> controller;
    StreamSubscription<void>? sub;
    controller = StreamController<QuerySnapshot<Map<String, dynamic>>>(
      onListen: () {
        controller.add(_FakeQuerySnapshot(_evaluate()));
        sub = _db.notifierFor(_collectionName).stream.listen((_) {
          if (!controller.isClosed) {
            controller.add(_FakeQuerySnapshot(_evaluate()));
          }
        });
      },
      onCancel: () => sub?.cancel(),
    );
    return controller.stream;
  }
}

class _FakeCollectionReference extends _FakeQuery
    implements CollectionReference<Map<String, dynamic>> {
  _FakeCollectionReference(super.db, super.collectionName);

  @override
  DocumentReference<Map<String, dynamic>> doc([String? path]) {
    final id = (path == null || path.isEmpty)
        ? _db.nextId(_collectionName)
        : path;
    return _FakeDocumentReference(_db, _collectionName, id);
  }
}

class _FakeDocumentReference extends Fake
    implements DocumentReference<Map<String, dynamic>> {
  _FakeDocumentReference(this._db, this._collectionName, this.id);

  final _InMemoryFirestore _db;
  final String _collectionName;

  @override
  final String id;

  @override
  Future<DocumentSnapshot<Map<String, dynamic>>> get([
    GetOptions? options,
  ]) async {
    final data = _db.storeFor(_collectionName)[id];
    return _FakeDocumentSnapshot(
      this,
      data == null ? null : Map<String, dynamic>.from(data),
    );
  }

  @override
  Future<void> set(Map<String, dynamic> data, [SetOptions? options]) async {
    _db.storeFor(_collectionName)[id] = _materializeServerTimestamps(
      data,
      DateTime.now(),
    );
    _db.notify(_collectionName);
  }

  @override
  Future<void> update(Map<Object, Object?> data) async {
    final store = _db.storeFor(_collectionName);
    final existing = store[id];
    if (existing == null) {
      throw StateError('Document $_collectionName/$id does not exist.');
    }
    final stringKeyed = <String, dynamic>{
      for (final entry in data.entries) entry.key.toString(): entry.value,
    };
    existing.addAll(_materializeServerTimestamps(stringKeyed, DateTime.now()));
    _db.notify(_collectionName);
  }
}

class _FakeDocumentSnapshot extends Fake
    implements DocumentSnapshot<Map<String, dynamic>> {
  _FakeDocumentSnapshot(this.reference, this._data);

  @override
  final DocumentReference<Map<String, dynamic>> reference;

  final Map<String, dynamic>? _data;

  @override
  String get id => reference.id;

  @override
  bool get exists => _data != null;

  @override
  Map<String, dynamic>? data() =>
      _data == null ? null : Map<String, dynamic>.from(_data);
}

class _FakeQueryDocumentSnapshot extends Fake
    implements QueryDocumentSnapshot<Map<String, dynamic>> {
  _FakeQueryDocumentSnapshot(this.reference, this._data);

  @override
  final DocumentReference<Map<String, dynamic>> reference;

  final Map<String, dynamic> _data;

  @override
  String get id => reference.id;

  @override
  bool get exists => true;

  @override
  Map<String, dynamic> data() => Map<String, dynamic>.from(_data);
}

class _FakeQuerySnapshot extends Fake
    implements QuerySnapshot<Map<String, dynamic>> {
  _FakeQuerySnapshot(this.docs);

  @override
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> docs;
}

class _FakeWriteBatch extends Fake implements WriteBatch {
  final List<Future<void> Function()> _ops = <Future<void> Function()>[];

  @override
  void set<T>(
    DocumentReference<T> document,
    T data, [
    SetOptions? options,
  ]) {
    _ops.add(() => document.set(data, options));
  }

  @override
  void update<T>(DocumentReference<T> document, T data) {
    _ops.add(() => (document as dynamic).update(data as Map<Object, Object?>));
  }

  @override
  Future<void> commit() async {
    for (final op in _ops) {
      await op();
    }
  }
}

// Simple fakes for ItemService and UserService used in widget tests.

class _FakeItemService implements ItemService {
  _FakeItemService(List<LostFoundItem> initialItems)
    : _items = List<LostFoundItem>.from(initialItems);

  final List<LostFoundItem> _items;
  final StreamController<List<LostFoundItem>> _controller =
      StreamController<List<LostFoundItem>>.broadcast();

  String? lastUpdatedItemId;
  String? lastUpdatedStatus;
  String? lastDeletedItemId;

  @override
  Stream<List<LostFoundItem>> streamItems({
    String? type,
    String? category,
    String? location,
  }) {
    late StreamController<List<LostFoundItem>> proxy;
    StreamSubscription<List<LostFoundItem>>? sub;
    proxy = StreamController<List<LostFoundItem>>(
      onListen: () {
        proxy.add(List<LostFoundItem>.from(_items));
        sub = _controller.stream.listen((list) {
          proxy.add(List<LostFoundItem>.from(list));
        });
      },
      onCancel: () => sub?.cancel(),
    );
    return proxy.stream;
  }

  @override
  Future<ItemPageResult> fetchItemsPage({
    String? type,
    String? category,
    String? location,
    String? status,
    int limit = ItemService.defaultPageSize,
    DocumentSnapshot<Map<String, dynamic>>? startAfter,
    bool includeArchived = false,
  }) async {
    final page = _items.take(limit).toList();
    return ItemPageResult(
      items: page,
      lastDocument: null,
      hasMore: _items.length > limit,
    );
  }

  @override
  Future<List<LostFoundItem>> fetchMatchCandidates({
    required LostFoundItem targetItem,
    int maxPerQuery = 30,
  }) async => const <LostFoundItem>[];

  @override
  Future<LostFoundItem> createItem(
    LostFoundItem item, {
    XFile? imageFile,
    String? verificationQuestion,
    String? verificationAnswer,
  }) async {
    final created = item.copyWith(id: 'item_${_items.length + 1}');
    _items.insert(0, created);
    _controller.add(List<LostFoundItem>.from(_items));
    return created;
  }

  @override
  Future<LostFoundItem> updateItem(
    LostFoundItem item, {
    XFile? imageFile,
    bool clearImage = false,
    String? verificationQuestion,
    String? verificationAnswer,
    bool updateVerification = false,
    bool updateLocation = false,
  }) async => item;

  @override
  Future<String?> getVerificationQuestion(String itemId) async => null;

  @override
  Future<String?> getVerificationAnswer(String itemId) async => null;

  @override
  Future<int> archiveStaleItems({int olderThanDays = 90}) async => 0;

  @override
  Future<void> updateItemStatus(String itemId, String status) async {
    lastUpdatedItemId = itemId;
    lastUpdatedStatus = status;
    final idx = _items.indexWhere((element) => element.id == itemId);
    if (idx != -1) {
      _items[idx] = _items[idx].copyWith(status: status);
      _controller.add(List<LostFoundItem>.from(_items));
    }
  }

  @override
  Future<void> deleteItem(String itemId) async {
    lastDeletedItemId = itemId;
    _items.removeWhere((element) => element.id == itemId);
    _controller.add(List<LostFoundItem>.from(_items));
  }

  void dispose() {
    _controller.close();
  }
}

class _FakeUserService extends Fake implements UserService {
  _FakeUserService(List<AppUser> initialUsers)
    : _users = List<AppUser>.from(initialUsers);

  final List<AppUser> _users;
  final StreamController<List<AppUser>> _controller =
      StreamController<List<AppUser>>.broadcast();

  @override
  Stream<List<AppUser>> streamAllUsers() {
    late StreamController<List<AppUser>> proxy;
    StreamSubscription<List<AppUser>>? sub;
    proxy = StreamController<List<AppUser>>(
      onListen: () {
        proxy.add(List<AppUser>.from(_users));
        sub = _controller.stream.listen((list) {
          proxy.add(List<AppUser>.from(list));
        });
      },
      onCancel: () => sub?.cancel(),
    );
    return proxy.stream;
  }

  @override
  Future<void> updateUserRole({
    required String uid,
    required UserRole role,
  }) async {
    final idx = _users.indexWhere((u) => u.uid == uid);
    if (idx != -1) {
      final old = _users[idx];
      _users[idx] = AppUser(
        uid: old.uid,
        email: old.email,
        displayName: old.displayName,
        photoUrl: old.photoUrl,
        role: role,
        campus: old.campus,
        createdAt: old.createdAt,
        lastLoginAt: old.lastLoginAt,
      );
      _controller.add(List<AppUser>.from(_users));
    }
  }

  void dispose() {
    _controller.close();
  }
}

void main() {
  const studentA = AppUser(
    uid: 'uid_student_a',
    email: '231001@students.au.edu.pk',
    displayName: 'Ayesha Khan',
    photoUrl: null,
    role: UserRole.student,
    campus: AppUser.defaultCampus,
  );

  const studentB = AppUser(
    uid: 'uid_student_b',
    email: '231002@students.au.edu.pk',
    displayName: 'Usman Tariq',
    photoUrl: null,
    role: UserRole.student,
    campus: AppUser.defaultCampus,
  );

  const studentC = AppUser(
    uid: 'uid_student_c',
    email: '231003@students.au.edu.pk',
    displayName: 'Zainab Ali',
    photoUrl: null,
    role: UserRole.student,
    campus: AppUser.defaultCampus,
  );

  const moderatorUser = AppUser(
    uid: 'uid_mod',
    email: 'mod@students.au.edu.pk',
    displayName: 'Hamza Raza',
    photoUrl: null,
    role: UserRole.moderator,
    campus: AppUser.defaultCampus,
  );

  const adminUser = AppUser(
    uid: 'uid_admin',
    email: 'admin@students.au.edu.pk',
    displayName: 'Bilal Ahmed',
    photoUrl: null,
    role: UserRole.admin,
    campus: AppUser.defaultCampus,
  );

  final foundWallet = LostFoundItem(
    id: 'item_wallet',
    type: LostFoundItem.typeFound,
    title: 'Blue Leather Wallet',
    description: 'Found near Library entrance.',
    category: 'Wallets & Bags',
    campusLocation: 'Library',
    incidentDate: DateTime(2026, 12, 10, 10, 0),
    createdAt: DateTime(2026, 12, 10, 10, 5),
    updatedAt: DateTime(2026, 12, 10, 10, 5),
    status: LostFoundItem.statusOpen,
    postedByUid: studentB.uid,
    postedByName: studentB.displayName,
    postedByEmail: studentB.email,
  );

  final lostCalculator = LostFoundItem(
    id: 'item_calc',
    type: LostFoundItem.typeLost,
    title: 'Silver Casio Calculator',
    description: 'Left in C-Block Room 204 after class.',
    category: 'Electronics',
    campusLocation: 'C-Block',
    incidentDate: DateTime(2026, 12, 11, 9, 0),
    createdAt: DateTime(2026, 12, 11, 9, 15),
    updatedAt: DateTime(2026, 12, 11, 9, 15),
    status: LostFoundItem.statusOpen,
    postedByUid: studentA.uid,
    postedByName: studentA.displayName,
    postedByEmail: studentA.email,
  );

  final resolvedCard = LostFoundItem(
    id: 'item_id',
    type: LostFoundItem.typeFound,
    title: 'AU Student ID Card',
    description: 'Returned to owner at Lower Cafe counter.',
    category: 'ID Cards & Documents',
    campusLocation: 'Lower Cafe',
    incidentDate: DateTime(2026, 12, 9, 12, 0),
    createdAt: DateTime(2026, 12, 9, 12, 5),
    updatedAt: DateTime(2026, 12, 9, 14, 0),
    status: LostFoundItem.statusResolved,
    postedByUid: studentB.uid,
    postedByName: studentB.displayName,
    postedByEmail: studentB.email,
  );

  group('ItemClaim serialization', () {
    test('fromMap parses all fields and normalizes casing/whitespace', () {
      final created = DateTime(2026, 12, 11, 12, 0);
      final updated = DateTime(2026, 12, 11, 13, 30);

      final claim = ItemClaim.fromMap(<String, dynamic>{
        'itemId': '  item_wallet  ',
        'itemTitle': '  Blue Leather Wallet ',
        'itemType': 'FOUND',
        'posterUid': studentB.uid,
        'claimantUid': studentA.uid,
        'claimantName': '  Ayesha Khan ',
        'claimantEmail': '231001@STUDENTS.AU.EDU.PK',
        'verificationDetails': '  Has AU ID 231001 and a Metro card inside. ',
        'contactNote': '  Meet at Central Library at 2 PM ',
        'status': 'APPROVED',
        'reviewerNote': '  ID verified in person. ',
        'createdAt': Timestamp.fromDate(created),
        'updatedAt': Timestamp.fromDate(updated),
      }, id: 'claim_1');

      expect(claim.id, 'claim_1');
      expect(claim.itemId, 'item_wallet');
      expect(claim.itemTitle, 'Blue Leather Wallet');
      expect(claim.itemType, LostFoundItem.typeFound);
      expect(claim.isFoundItem, isTrue);
      expect(claim.posterUid, studentB.uid);
      expect(claim.claimantUid, studentA.uid);
      expect(claim.claimantName, 'Ayesha Khan');
      expect(claim.claimantEmail, '231001@students.au.edu.pk');
      expect(
        claim.verificationDetails,
        'Has AU ID 231001 and a Metro card inside.',
      );
      expect(claim.contactNote, 'Meet at Central Library at 2 PM');
      expect(claim.status, ItemClaim.statusApproved);
      expect(claim.isApproved, isTrue);
      expect(claim.reviewerNote, 'ID verified in person.');
      expect(claim.createdAt, created);
      expect(claim.updatedAt, updated);
    });

    test('fromMap normalizes unknown itemType and status safely', () {
      final claim = ItemClaim.fromMap(<String, dynamic>{
        'itemId': 'item_1',
        'itemTitle': 'Item',
        'itemType': 'mystery',
        'posterUid': 'u1',
        'claimantUid': 'u2',
        'claimantName': 'Student',
        'claimantEmail': 's@students.au.edu.pk',
        'verificationDetails': 'Detailed verification proof string.',
        'status': 'invalid',
      }, id: 'claim_fallback');

      expect(claim.itemType, LostFoundItem.typeLost);
      expect(claim.status, ItemClaim.statusPending);
      expect(claim.isPending, isTrue);
      expect(claim.contactNote, isNull);
      expect(claim.reviewerNote, isNull);
    });

    test('toFirestore and copyWith handle timestamps and nullable fields', () {
      final claim = ItemClaim(
        id: 'c1',
        itemId: foundWallet.id,
        itemTitle: foundWallet.title,
        itemType: foundWallet.type,
        posterUid: foundWallet.postedByUid,
        claimantUid: studentA.uid,
        claimantName: studentA.displayName,
        claimantEmail: studentA.email,
        verificationDetails: 'Contains Air University student ID card.',
        contactNote: 'C-Block Entrance',
      );

      final firestoreMap = claim.toFirestore();
      expect(firestoreMap['id'], 'c1');
      expect(firestoreMap['status'], ItemClaim.statusPending);
      expect(firestoreMap['createdAt'], isA<FieldValue>());
      expect(firestoreMap['updatedAt'], isA<FieldValue>());

      final cleared = claim.copyWith(
        status: ItemClaim.statusRejected,
        reviewerNote: 'Details did not match.',
        clearContactNote: true,
      );
      expect(cleared.status, ItemClaim.statusRejected);
      expect(cleared.contactNote, isNull);
      expect(cleared.reviewerNote, 'Details did not match.');
    });
  });

  group('ClaimService workflows', () {
    late _InMemoryFirestore db;
    late ClaimService claimService;

    setUp(() async {
      db = _InMemoryFirestore();
      claimService = ClaimService(firestore: db);
      await db.collection('items').doc(foundWallet.id).set(
        foundWallet.toFirestore(),
      );
    });

    tearDown(() {
      db.dispose();
    });

    test(
      'submitClaim creates pending claim, updates open item to claimed, and prevents duplicate pending claims',
      () async {
        final claim = ItemClaim(
          id: '',
          itemId: foundWallet.id,
          itemTitle: foundWallet.title,
          itemType: foundWallet.type,
          posterUid: foundWallet.postedByUid,
          claimantUid: studentA.uid,
          claimantName: studentA.displayName,
          claimantEmail: studentA.email,
          verificationDetails: 'Inside pocket has my AU ID 231001 and stickers.',
          contactNote: 'Meet at C-Block Entrance',
        );

        final submitted = await claimService.submitClaim(claim);
        expect(submitted.id, '${foundWallet.id}_${studentA.uid}');
        expect(submitted.status, ItemClaim.statusPending);

        final itemSnap = await db.collection('items').doc(foundWallet.id).get();
        expect(itemSnap.data()?['status'], LostFoundItem.statusClaimed);

        await expectLater(
          () => claimService.submitClaim(claim),
          throwsA(isA<DuplicateClaimException>()),
        );
      },
    );

    test(
      'withdrawClaim allows claimant to withdraw pending claim and blocks resubmission',
      () async {
        final submitted = await claimService.submitClaim(
          ItemClaim(
            id: '',
            itemId: foundWallet.id,
            itemTitle: foundWallet.title,
            itemType: foundWallet.type,
            posterUid: foundWallet.postedByUid,
            claimantUid: studentA.uid,
            claimantName: studentA.displayName,
            claimantEmail: studentA.email,
            verificationDetails: 'Wallet has my AU Student ID 231001.',
          ),
        );

        await claimService.withdrawClaim(
          claimId: submitted.id,
          claimantUid: studentA.uid,
        );

        final afterWithdraw = await db.collection('claims').doc(submitted.id).get();
        expect(afterWithdraw.data()?['status'], ItemClaim.statusWithdrawn);

        await expectLater(
          () => claimService.submitClaim(
            ItemClaim(
              id: '',
              itemId: foundWallet.id,
              itemTitle: foundWallet.title,
              itemType: foundWallet.type,
              posterUid: foundWallet.postedByUid,
              claimantUid: studentA.uid,
              claimantName: studentA.displayName,
              claimantEmail: studentA.email,
              verificationDetails: 'Trying to submit again after withdraw.',
            ),
          ),
          throwsA(isA<DuplicateClaimException>()),
        );
      },
    );

    test(
      'submitClaim rejects fake posterUid override and uses actual item owner',
      () async {
        final submitted = await claimService.submitClaim(
          ItemClaim(
            id: '',
            itemId: foundWallet.id,
            itemTitle: foundWallet.title,
            itemType: foundWallet.type,
            posterUid: 'attacker_fake_poster_uid',
            claimantUid: studentA.uid,
            claimantName: studentA.displayName,
            claimantEmail: studentA.email,
            verificationDetails: 'Contains student card 231001 and metro card.',
          ),
        );

        expect(submitted.posterUid, foundWallet.postedByUid);
      },
    );

    test(
      'submitClaim generates claimant handover code, reviewClaim preserves it, and confirmHandover succeeds once',
      () async {
        final submitted = await claimService.submitClaim(
          ItemClaim(
            id: '',
            itemId: foundWallet.id,
            itemTitle: foundWallet.title,
            itemType: foundWallet.type,
            posterUid: foundWallet.postedByUid,
            claimantUid: studentA.uid,
            claimantName: studentA.displayName,
            claimantEmail: studentA.email,
            verificationDetails: 'Contains student card 231001 inside zipper.',
          ),
        );

        final codeAtSubmit = await claimService.getHandoverCode(submitted.id);
        expect(codeAtSubmit, isNotNull);
        expect(codeAtSubmit!.length, 8);

        await claimService.reviewClaim(
          claimId: submitted.id,
          itemId: foundWallet.id,
          decision: ItemClaim.statusApproved,
        );

        // Approval must NOT overwrite the claimant-generated handover code.
        final codeAfterApprove = await claimService.getHandoverCode(submitted.id);
        expect(codeAfterApprove, codeAtSubmit);

        var itemSnap = await db.collection('items').doc(foundWallet.id).get();
        expect(itemSnap.data()?['activeClaimCount'], 0);
        expect(itemSnap.data()?['approvedClaimCount'], 1);
        expect(itemSnap.data()?['approvedUnconfirmedCount'], 1);

        await claimService.confirmHandover(
          claimId: submitted.id,
          enteredCode: codeAtSubmit,
        );

        final claimSnap = await db.collection('claims').doc(submitted.id).get();
        expect(claimSnap.data()?['handoverConfirmed'], isTrue);

        itemSnap = await db.collection('items').doc(foundWallet.id).get();
        expect(itemSnap.data()?['approvedClaimCount'], 1);
        expect(itemSnap.data()?['approvedUnconfirmedCount'], 0);

        // Duplicate handover confirmation must be blocked.
        await expectLater(
          () => claimService.confirmHandover(
            claimId: submitted.id,
            enteredCode: codeAtSubmit,
          ),
          throwsA(isA<ClaimOperationException>()),
        );
      },
    );

    test(
      'reviewClaim approval resolves item and auto-rejects other pending claims',
      () async {
        final first = await claimService.submitClaim(
          ItemClaim(
            id: '',
            itemId: foundWallet.id,
            itemTitle: foundWallet.title,
            itemType: foundWallet.type,
            posterUid: foundWallet.postedByUid,
            claimantUid: studentA.uid,
            claimantName: studentA.displayName,
            claimantEmail: studentA.email,
            verificationDetails: 'Wallet has my AU Student ID 231001.',
          ),
        );
        final second = await claimService.submitClaim(
          ItemClaim(
            id: '',
            itemId: foundWallet.id,
            itemTitle: foundWallet.title,
            itemType: foundWallet.type,
            posterUid: foundWallet.postedByUid,
            claimantUid: studentC.uid,
            claimantName: studentC.displayName,
            claimantEmail: studentC.email,
            verificationDetails: 'Wallet has a blue keychain attached.',
          ),
        );

        await claimService.reviewClaim(
          claimId: first.id,
          itemId: foundWallet.id,
          decision: ItemClaim.statusApproved,
          reviewerNote: 'Verified ID card at Central Library.',
        );

        final firstSnap = await db.collection('claims').doc(first.id).get();
        final secondSnap = await db.collection('claims').doc(second.id).get();
        final itemSnap = await db.collection('items').doc(foundWallet.id).get();

        expect(firstSnap.data()?['status'], ItemClaim.statusApproved);
        expect(
          firstSnap.data()?['reviewerNote'],
          'Verified ID card at Central Library.',
        );
        expect(secondSnap.data()?['status'], ItemClaim.statusRejected);
        expect(itemSnap.data()?['status'], LostFoundItem.statusResolved);
      },
    );

    test(
      'reviewClaim rejection keeps item claimed while another pending claim exists, then reverts to open when last pending claim is rejected',
      () async {
        final first = await claimService.submitClaim(
          ItemClaim(
            id: '',
            itemId: foundWallet.id,
            itemTitle: foundWallet.title,
            itemType: foundWallet.type,
            posterUid: foundWallet.postedByUid,
            claimantUid: studentA.uid,
            claimantName: studentA.displayName,
            claimantEmail: studentA.email,
            verificationDetails: 'Contains student card and library slip.',
          ),
        );
        final second = await claimService.submitClaim(
          ItemClaim(
            id: '',
            itemId: foundWallet.id,
            itemTitle: foundWallet.title,
            itemType: foundWallet.type,
            posterUid: foundWallet.postedByUid,
            claimantUid: studentC.uid,
            claimantName: studentC.displayName,
            claimantEmail: studentC.email,
            verificationDetails: 'Blue leather wallet with silver zipper.',
          ),
        );

        // Reject first -> second is still pending -> item stays claimed
        await claimService.reviewClaim(
          claimId: first.id,
          itemId: foundWallet.id,
          decision: ItemClaim.statusRejected,
          reviewerNote: 'Details incomplete.',
        );

        var itemSnap = await db.collection('items').doc(foundWallet.id).get();
        expect(itemSnap.data()?['status'], LostFoundItem.statusClaimed);

        // Reject second -> no pending claims left -> item reverts to open
        await claimService.reviewClaim(
          claimId: second.id,
          itemId: foundWallet.id,
          decision: ItemClaim.statusRejected,
          reviewerNote: 'Did not match wallet contents.',
        );

        itemSnap = await db.collection('items').doc(foundWallet.id).get();
        expect(itemSnap.data()?['status'], LostFoundItem.statusOpen);
      },
    );
  });

  group('Module 3 UI workflows', () {
    testWidgets(
      'ItemDetailScreen validates and submits claim, then renders Pending Review status',
      (WidgetTester tester) async {
        final db = _InMemoryFirestore();
        addTearDown(db.dispose);
        await db.collection('items').doc(foundWallet.id).set(
          foundWallet.toFirestore(),
        );
        final claimService = ClaimService(firestore: db);

        await tester.pumpWidget(
          MaterialApp(
            home: ItemDetailScreen(
              item: foundWallet,
              currentUser: studentA,
              claimService: claimService,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Claim / Contact Finder'));
        await tester.tap(find.text('Claim / Contact Finder'));
        await tester.pumpAndSettle();

        // Trigger short-proof validation
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Verification Proof'),
          'Too short',
        );
        await tester.tap(find.text('Submit Claim Request'));
        await tester.pump();
        expect(
          find.text(
            'Please provide at least 10 characters of verification details.',
          ),
          findsOneWidget,
        );

        // Enter valid proof and optional campus handoff note
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Verification Proof'),
          'Inside the wallet is my AU Student ID 231001 and a green pen.',
        );
        await tester.enterText(
          find.widgetWithText(
            TextFormField,
            'Campus Handoff / Contact Note (Optional)',
          ),
          'Meet at Central Library desk at 3 PM',
        );

        await tester.tap(find.text('Submit Claim Request'));
        await tester.pumpAndSettle();

        expect(find.text('Your Claim Status'), findsOneWidget);
        expect(find.text('Pending Review'), findsOneWidget);
        expect(find.text('Claimed'), findsOneWidget);
      },
    );

    testWidgets(
      'ItemDetailScreen lets item poster approve incoming claim with reviewer note',
      (WidgetTester tester) async {
        final db = _InMemoryFirestore();
        addTearDown(db.dispose);
        await db.collection('items').doc(foundWallet.id).set(
          foundWallet.toFirestore(),
        );
        final claimService = ClaimService(firestore: db);
        await claimService.submitClaim(
          ItemClaim(
            id: '',
            itemId: foundWallet.id,
            itemTitle: foundWallet.title,
            itemType: foundWallet.type,
            posterUid: foundWallet.postedByUid,
            claimantUid: studentA.uid,
            claimantName: studentA.displayName,
            claimantEmail: studentA.email,
            verificationDetails: 'Contains my AU Student ID 231001.',
            contactNote: 'C-Block Entrance',
          ),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: ItemDetailScreen(
              item: foundWallet.copyWith(status: LostFoundItem.statusClaimed),
              currentUser: studentB,
              claimService: claimService,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Incoming Claims'), findsOneWidget);
        expect(find.text('Ayesha Khan'), findsOneWidget);
        expect(find.text('Approve Handoff'), findsOneWidget);
        expect(find.text('Reject'), findsOneWidget);

        await tester.ensureVisible(find.text('Approve Handoff'));
        await tester.tap(find.text('Approve Handoff'));
        await tester.pumpAndSettle();

        expect(find.text('Approve Handoff?'), findsOneWidget);
        await tester.enterText(
          find.widgetWithText(TextField, 'Reviewer Note (Optional)'),
          'Verified ID card at C-Block.',
        );
        await tester.tap(find.text('Approve Handoff').last);
        await tester.pumpAndSettle();

        expect(find.text('Approved'), findsOneWidget);
        expect(find.text('Resolved'), findsOneWidget);
        expect(
          find.text('Reviewer Note: Verified ID card at C-Block.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'StudentHomeScreen opens MyActivityScreen with My Posts and My Claims tabs',
      (WidgetTester tester) async {
        final db = _InMemoryFirestore();
        addTearDown(db.dispose);
        await db.collection('items').doc(foundWallet.id).set(
          foundWallet.toFirestore(),
        );
        await db.collection('items').doc(lostCalculator.id).set(
          lostCalculator.toFirestore(),
        );
        final claimService = ClaimService(firestore: db);
        final fakeItemService = _FakeItemService(<LostFoundItem>[
          lostCalculator,
          foundWallet,
        ]);
        addTearDown(fakeItemService.dispose);

        // Student B claims Student A's lost calculator; Student A claims Student B's wallet
        await claimService.submitClaim(
          ItemClaim(
            id: '',
            itemId: lostCalculator.id,
            itemTitle: lostCalculator.title,
            itemType: lostCalculator.type,
            posterUid: studentA.uid,
            claimantUid: studentB.uid,
            claimantName: studentB.displayName,
            claimantEmail: studentB.email,
            verificationDetails: 'Found on desk 4 in C-Block Room 204.',
          ),
        );
        final walletClaim = await claimService.submitClaim(
          ItemClaim(
            id: '',
            itemId: foundWallet.id,
            itemTitle: foundWallet.title,
            itemType: foundWallet.type,
            posterUid: studentB.uid,
            claimantUid: studentA.uid,
            claimantName: studentA.displayName,
            claimantEmail: studentA.email,
            verificationDetails: 'Wallet contains AU Student ID 231001.',
          ),
        );
        await claimService.reviewClaim(
          claimId: walletClaim.id,
          itemId: foundWallet.id,
          decision: ItemClaim.statusRejected,
          reviewerNote: 'Wrong color described.',
        );

        await tester.pumpWidget(
          MaterialApp(
            home: StudentHomeScreen(
              user: studentA,
              authService: AuthService(),
              itemService: fakeItemService,
              claimService: claimService,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('My Activity'), findsOneWidget);
        await tester.tap(find.text('My Activity'));
        await tester.pumpAndSettle();

        expect(find.byType(MyActivityScreen), findsOneWidget);
        expect(find.text('My Posts'), findsOneWidget);
        expect(find.text('My Claims'), findsOneWidget);

        // My Posts tab: shows Student A's post and incoming pending claim count
        expect(find.text('Silver Casio Calculator'), findsOneWidget);
        expect(find.text('1 pending • 1 total'), findsOneWidget);

        // Switch to My Claims tab
        await tester.tap(find.text('My Claims'));
        await tester.pumpAndSettle();

        expect(find.text('Blue Leather Wallet'), findsOneWidget);
        expect(find.text('Rejected'), findsOneWidget);
        expect(
          find.text('Reviewer Note: Wrong color described.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'StaffDashboardScreen renders live metrics and moderation tabs for Admin and Moderator',
      (WidgetTester tester) async {
        final db = _InMemoryFirestore();
        addTearDown(db.dispose);
        await db.collection('items').doc(foundWallet.id).set(
          foundWallet.toFirestore(),
        );
        await db.collection('items').doc(lostCalculator.id).set(
          lostCalculator.toFirestore(),
        );
        await db.collection('items').doc(resolvedCard.id).set(
          resolvedCard.toFirestore(),
        );
        final claimService = ClaimService(firestore: db);
        await claimService.submitClaim(
          ItemClaim(
            id: '',
            itemId: foundWallet.id,
            itemTitle: foundWallet.title,
            itemType: foundWallet.type,
            posterUid: foundWallet.postedByUid,
            claimantUid: studentA.uid,
            claimantName: studentA.displayName,
            claimantEmail: studentA.email,
            verificationDetails: 'Contains AU Student ID 231001.',
          ),
        );

        final fakeItemService = _FakeItemService(<LostFoundItem>[
          lostCalculator,
          foundWallet.copyWith(status: LostFoundItem.statusClaimed),
          resolvedCard,
        ]);
        addTearDown(fakeItemService.dispose);

        final fakeUserService = _FakeUserService(<AppUser>[
          adminUser,
          moderatorUser,
          studentA,
        ]);
        addTearDown(fakeUserService.dispose);

        // 1. Moderator sees 2 tabs (no Users & Roles tab)
        await tester.pumpWidget(
          MaterialApp(
            home: StaffDashboardScreen(
              user: moderatorUser,
              authService: AuthService(),
              itemService: fakeItemService,
              claimService: claimService,
              userService: fakeUserService,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('CampusFind Moderator'), findsOneWidget);
        expect(find.text('Open Items'), findsOneWidget);
        expect(find.text('Pending Claims'), findsOneWidget);
        expect(find.text('Resolved Items'), findsOneWidget);
        expect(find.text('Claims (1)'), findsOneWidget);
        expect(find.text('Items (3)'), findsOneWidget);
        expect(find.text('Reports (0)'), findsOneWidget);
        expect(find.text('Users & Roles'), findsNothing);

        // 2. Admin sees all 3 tabs and can promote/demote a student
        await tester.pumpWidget(
          MaterialApp(
            home: StaffDashboardScreen(
              user: adminUser,
              authService: AuthService(),
              itemService: fakeItemService,
              claimService: claimService,
              userService: fakeUserService,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('CampusFind Admin'), findsOneWidget);
        expect(find.text('Users & Roles'), findsOneWidget);
        expect(find.text('Reports (0)'), findsOneWidget);
        expect(find.text('Blue Leather Wallet'), findsOneWidget);

        // Switch to Items tab and resolve lostCalculator
        await tester.tap(find.text('Items (3)'));
        await tester.pumpAndSettle();
        expect(find.text('Silver Casio Calculator'), findsOneWidget);
        await tester.tap(find.text('Mark Resolved').first);
        await tester.pumpAndSettle();
        expect(fakeItemService.lastUpdatedStatus, LostFoundItem.statusResolved);

        // Switch to Users & Roles tab and promote Ayesha Khan to Moderator
        await tester.tap(find.text('Users & Roles'));
        await tester.pumpAndSettle();
        expect(find.text('Ayesha Khan'), findsOneWidget);
        expect(find.text('(You)'), findsOneWidget);

        await tester.tap(
          find.byKey(Key('role_dropdown_${studentA.uid}')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Moderator').last);
        await tester.pumpAndSettle();

        expect(
          find.text('Updated Ayesha Khan to Moderator.'),
          findsOneWidget,
        );
      },
    );
  });
}
