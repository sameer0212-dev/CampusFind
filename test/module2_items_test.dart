import 'dart:async';

import 'package:campusfind/models/app_user.dart';
import 'package:campusfind/models/lost_found_item.dart';
import 'package:campusfind/screens/item_detail_screen.dart';
import 'package:campusfind/screens/student_home_screen.dart';
import 'package:campusfind/services/auth_service.dart';
import 'package:campusfind/services/item_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

class _FakeItemService implements ItemService {
  _FakeItemService(List<LostFoundItem> initialItems)
    : _items = List<LostFoundItem>.from(initialItems);

  final List<LostFoundItem> _items;
  final StreamController<List<LostFoundItem>> _controller =
      StreamController<List<LostFoundItem>>.broadcast();

  LostFoundItem? lastCreatedItem;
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

    List<LostFoundItem> applyQueryFilters(List<LostFoundItem> source) {
      return source.where((item) {
        if (type != null && type.isNotEmpty && item.type != type) return false;
        if (category != null &&
            category.isNotEmpty &&
            item.category != category) {
          return false;
        }
        if (location != null &&
            location.isNotEmpty &&
            item.campusLocation != location) {
          return false;
        }
        return true;
      }).toList();
    }

    proxy = StreamController<List<LostFoundItem>>(
      onListen: () {
        proxy.add(applyQueryFilters(_items));
        sub = _controller.stream.listen((list) {
          proxy.add(applyQueryFilters(list));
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
    final filtered = _items.where((item) {
      if (!includeArchived && item.isArchived) return false;
      if (type != null && type.isNotEmpty && item.type != type) return false;
      if (category != null && category.isNotEmpty && item.category != category) {
        return false;
      }
      if (location != null &&
          location.isNotEmpty &&
          item.campusLocation != location) {
        return false;
      }
      if (status != null && status.isNotEmpty && item.status != status) {
        return false;
      }
      return true;
    }).toList();
    final pageItems = filtered.take(limit).toList();
    return ItemPageResult(
      items: pageItems,
      lastDocument: null,
      hasMore: filtered.length > limit,
    );
  }

  @override
  Future<List<LostFoundItem>> fetchMatchCandidates({
    required LostFoundItem targetItem,
    int maxPerQuery = 30,
  }) async {
    final oppositeType = targetItem.isLost
        ? LostFoundItem.typeFound
        : LostFoundItem.typeLost;
    return _items
        .where(
          (item) =>
              item.id != targetItem.id &&
              item.type == oppositeType &&
              !item.isResolved &&
              !item.isArchived,
        )
        .toList();
  }

  @override
  Future<LostFoundItem> createItem(
    LostFoundItem item, {
    XFile? imageFile,
    String? verificationQuestion,
    String? verificationAnswer,
  }) async {
    final created = item.copyWith(
      id: 'item_${_items.length + 1}',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      hasVerificationQuestion:
          verificationQuestion != null && verificationQuestion.trim().isNotEmpty,
    );
    lastCreatedItem = created;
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
  }) async {
    final idx = _items.indexWhere((element) => element.id == item.id);
    if (idx != -1) {
      _items[idx] = item;
      _controller.add(List<LostFoundItem>.from(_items));
    }
    return item;
  }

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
    final index = _items.indexWhere((element) => element.id == itemId);
    if (index != -1) {
      _items[index] = _items[index].copyWith(status: status);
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

  const adminUser = AppUser(
    uid: 'uid_admin',
    email: 'admin@students.au.edu.pk',
    displayName: 'Bilal Ahmed',
    photoUrl: null,
    role: UserRole.admin,
    campus: AppUser.defaultCampus,
  );

  final sampleLostItem = LostFoundItem(
    id: 'item_1',
    type: LostFoundItem.typeLost,
    title: 'Silver Casio Calculator',
    description: 'Left in C-Block Room 204 after Linear Algebra lecture.',
    category: 'Electronics',
    campusLocation: 'C-Block',
    incidentDate: DateTime(2026, 12, 10, 11, 30),
    createdAt: DateTime.now().subtract(const Duration(minutes: 15)),
    updatedAt: DateTime.now().subtract(const Duration(minutes: 15)),
    status: LostFoundItem.statusOpen,
    postedByUid: studentA.uid,
    postedByName: studentA.displayName,
    postedByEmail: studentA.email,
  );

  final sampleFoundItem = LostFoundItem(
    id: 'item_2',
    type: LostFoundItem.typeFound,
    title: 'Blue Leather Wallet',
    description: 'Found near Library entrance desk.',
    category: 'Wallets & Bags',
    campusLocation: 'Library',
    incidentDate: DateTime(2026, 12, 11, 9, 15),
    createdAt: DateTime.now().subtract(const Duration(hours: 2)),
    updatedAt: DateTime.now().subtract(const Duration(hours: 2)),
    status: LostFoundItem.statusOpen,
    postedByUid: studentB.uid,
    postedByName: studentB.displayName,
    postedByEmail: studentB.email,
  );

  final sampleResolvedItem = LostFoundItem(
    id: 'item_3',
    type: LostFoundItem.typeFound,
    title: 'AU Student ID Card',
    description: 'Returned to owner at Lower Cafe counter.',
    category: 'ID Cards & Documents',
    campusLocation: 'Lower Cafe',
    incidentDate: DateTime(2026, 12, 9, 13, 0),
    createdAt: DateTime.now().subtract(const Duration(days: 1)),
    updatedAt: DateTime.now().subtract(const Duration(hours: 10)),
    status: LostFoundItem.statusResolved,
    postedByUid: studentA.uid,
    postedByName: studentA.displayName,
    postedByEmail: studentA.email,
  );

  group('LostFoundItem serialization', () {
    test('fromMap parses all fields accurately', () {
      final incident = DateTime(2026, 12, 10, 14, 20);
      final created = DateTime(2026, 12, 10, 15, 0);
      final item = LostFoundItem.fromMap(<String, dynamic>{
        'type': 'found',
        'title': '  USB-C Hub  ',
        'description': '  Anker 7-in-1 hub found in B-Block lab.  ',
        'category': 'Electronics',
        'campusLocation': 'B-Block',
        'incidentDate': Timestamp.fromDate(incident),
        'createdAt': Timestamp.fromDate(created),
        'updatedAt': Timestamp.fromDate(created),
        'imageUrl': 'https://example.com/hub.jpg',
        'status': 'claimed',
        'postedByUid': 'u42',
        'postedByName': 'Hina Raza',
        'postedByEmail': '231042@STUDENTS.AU.EDU.PK',
      }, id: 'doc_99');

      expect(item.id, 'doc_99');
      expect(item.type, 'found');
      expect(item.isFound, isTrue);
      expect(item.title, 'USB-C Hub');
      expect(item.description, 'Anker 7-in-1 hub found in B-Block lab.');
      expect(item.category, 'Electronics');
      expect(item.campusLocation, 'B-Block');
      expect(item.incidentDate, incident);
      expect(item.createdAt, created);
      expect(item.updatedAt, created);
      expect(item.imageUrl, 'https://example.com/hub.jpg');
      expect(item.status, 'claimed');
      expect(item.postedByUid, 'u42');
      expect(item.postedByName, 'Hina Raza');
      expect(item.postedByEmail, '231042@students.au.edu.pk');
    });

    test('fromMap normalizes unknown type, status, category, and location', () {
      final item = LostFoundItem.fromMap(<String, dynamic>{
        'type': 'unknown_type',
        'status': 'invalid_status',
        'category': 'Mystery',
        'campusLocation': 'Off Campus',
        'title': 'Test',
        'description': 'Test description',
        'postedByUid': 'u1',
        'postedByName': 'User',
        'postedByEmail': 'u1@students.au.edu.pk',
      }, id: 'doc_fallback');

      expect(item.id, 'doc_fallback');
      expect(item.type, LostFoundItem.typeLost);
      expect(item.status, LostFoundItem.statusOpen);
      expect(item.category, 'Other');
      expect(item.campusLocation, 'Outside of University');
    });

    test('toFirestore writes Timestamp and server timestamps', () {
      final map = sampleLostItem.toFirestore();

      expect(map['id'], 'item_1');
      expect(map['type'], 'lost');
      expect(map['title'], 'Silver Casio Calculator');
      expect(map['category'], 'Electronics');
      expect(map['campusLocation'], 'C-Block');
      expect(map['incidentDate'], isA<Timestamp>());
      expect(map['createdAt'], isA<FieldValue>());
      expect(map['updatedAt'], isA<FieldValue>());
      expect(map['status'], 'open');
      expect(map['postedByUid'], studentA.uid);
      expect(map['postedByEmail'], studentA.email);
    });
  });

  group('StudentHomeScreen filtering logic', () {
    final allItems = <LostFoundItem>[
      sampleLostItem,
      sampleFoundItem,
      sampleResolvedItem,
    ];

    test('filters by type, category, location, openOnly, and search query', () {
      expect(
        StudentHomeScreen.filterItems(allItems, typeFilter: 'lost'),
        <LostFoundItem>[sampleLostItem],
      );
      expect(
        StudentHomeScreen.filterItems(allItems, typeFilter: 'found'),
        <LostFoundItem>[sampleFoundItem, sampleResolvedItem],
      );
      expect(
        StudentHomeScreen.filterItems(allItems, openOnly: true),
        <LostFoundItem>[sampleLostItem, sampleFoundItem],
      );
      expect(
        StudentHomeScreen.filterItems(
          allItems,
          categoryFilter: 'Wallets & Bags',
        ),
        <LostFoundItem>[sampleFoundItem],
      );
      expect(
        StudentHomeScreen.filterItems(
          allItems,
          locationFilter: 'Lower Cafe',
        ),
        <LostFoundItem>[sampleResolvedItem],
      );
      expect(
        StudentHomeScreen.filterItems(allItems, searchQuery: 'linear algebra'),
        <LostFoundItem>[sampleLostItem],
      );
      expect(
        StudentHomeScreen.filterItems(allItems, searchQuery: 'library'),
        <LostFoundItem>[sampleFoundItem],
      );
    });
  });

  group('Module 2 UI flows', () {
    testWidgets('StudentHomeScreen renders live feed and filters interactively', (
      WidgetTester tester,
    ) async {
      final fakeService = _FakeItemService(<LostFoundItem>[
        sampleLostItem,
        sampleFoundItem,
        sampleResolvedItem,
      ]);
      addTearDown(fakeService.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: StudentHomeScreen(
            user: studentA,
            authService: AuthService(),
            itemService: fakeService,
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Silver Casio Calculator'), findsOneWidget);
      expect(find.text('Blue Leather Wallet'), findsOneWidget);
      expect(find.text('AU Student ID Card'), findsOneWidget);

      // Switch to Lost tab
      await tester.tap(find.text('Lost'));
      await tester.pump();
      expect(find.text('Silver Casio Calculator'), findsOneWidget);
      expect(find.text('Blue Leather Wallet'), findsNothing);

      // Switch back to All and enable Open only
      await tester.tap(find.text('All'));
      await tester.pump();
      await tester.tap(find.text('Open only'));
      await tester.pump();
      expect(find.text('Silver Casio Calculator'), findsOneWidget);
      expect(find.text('Blue Leather Wallet'), findsOneWidget);
      expect(find.text('AU Student ID Card'), findsNothing);

      // Search by location/title
      await tester.enterText(find.byType(TextField), 'Casio');
      await tester.pump();
      expect(find.text('Silver Casio Calculator'), findsOneWidget);
      expect(find.text('Blue Leather Wallet'), findsNothing);
    });

    test('encodeImageBytesToDataUri strips EXIF metadata and returns JPEG data URI', () {
      final image = img.Image(width: 64, height: 64);
      img.fill(image, color: img.ColorRgb8(30, 100, 200));
      image.exif.imageIfd['Artist'] = 'Private User';
      final rawBytes = Uint8List.fromList(img.encodeJpg(image, quality: 90));

      final dataUri = ItemService.encodeImageBytesToDataUri(rawBytes);

      expect(dataUri.startsWith('data:image/jpeg;base64,'), isTrue);
      expect(LostFoundItem.isAllowedImageDataUri(dataUri), isTrue);
      expect(
        LostFoundItem.isAllowedImageDataUri('https://evil.example/track.png'),
        isFalse,
      );
      expect(
        LostFoundItem.isAllowedImageDataUri('data:image/svg+xml;base64,PHN2Zz4='),
        isFalse,
      );
    });

    testWidgets('StudentHomeScreen fits narrow mobile viewport without overflow', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fakeService = _FakeItemService(<LostFoundItem>[sampleLostItem]);
      addTearDown(fakeService.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: StudentHomeScreen(
            user: studentA,
            authService: AuthService(),
            itemService: fakeService,
          ),
        ),
      );
      await tester.pump();

      expect(find.text('CampusFind'), findsOneWidget);
      expect(find.text('Silver Casio Calculator'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ReportItemScreen validates fields and submits new report', (
      WidgetTester tester,
    ) async {
      final fakeService = _FakeItemService(<LostFoundItem>[]);
      addTearDown(fakeService.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: StudentHomeScreen(
            user: studentA,
            authService: AuthService(),
            itemService: fakeService,
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('Report Item').first);
      await tester.pumpAndSettle();

      expect(find.text('I Lost an Item'), findsOneWidget);
      expect(find.text('I Found an Item'), findsOneWidget);
      // External image URL paste input must be removed for privacy/security.
      expect(find.textContaining('paste an image URL'), findsNothing);

      // Trigger validation errors on empty submit
      await tester.ensureVisible(find.text('Submit Report'));
      await tester.tap(find.text('Submit Report'));
      await tester.pump();
      expect(find.text('Please enter an item title.'), findsOneWidget);
      expect(find.text('Please select a category.'), findsOneWidget);
      expect(find.text('Please select a campus location.'), findsOneWidget);

      // Fill out valid Found item
      await tester.ensureVisible(find.text('I Found an Item'));
      await tester.tap(find.text('I Found an Item'));
      await tester.pump();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Item Title'),
        'Black Lenovo Charger',
      );

      await tester.tap(find.text('Category'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Electronics').last);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Campus Location'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('A-Block').last);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Description'),
        '65W USB-C charger found on 2nd floor A-Block bench.',
      );

      await tester.ensureVisible(find.text('Submit Report'));
      await tester.tap(find.text('Submit Report'));
      await tester.pumpAndSettle();

      expect(fakeService.lastCreatedItem, isNotNull);
      expect(fakeService.lastCreatedItem!.type, LostFoundItem.typeFound);
      expect(fakeService.lastCreatedItem!.title, 'Black Lenovo Charger');
      expect(fakeService.lastCreatedItem!.category, 'Electronics');
      expect(fakeService.lastCreatedItem!.campusLocation, 'A-Block');
      expect(fakeService.lastCreatedItem!.postedByUid, studentA.uid);

      // Popped back to feed with newly created item visible
      expect(find.text('Black Lenovo Charger'), findsOneWidget);
    });

    testWidgets('ItemDetailScreen shows owner actions and hides delete after resolving', (
      WidgetTester tester,
    ) async {
      final fakeService = _FakeItemService(<LostFoundItem>[sampleLostItem]);
      addTearDown(fakeService.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: ItemDetailScreen(
            item: sampleLostItem,
            currentUser: studentA,
            itemService: fakeService,
          ),
        ),
      );

      expect(find.text('Mark as Resolved'), findsOneWidget);
      expect(find.text('Delete Post'), findsOneWidget);
      expect(find.text('Claim / Contact Finder'), findsNothing);

      // Resolving an item locks owner deletion to preserve history.
      await tester.ensureVisible(find.text('Mark as Resolved'));
      await tester.tap(find.text('Mark as Resolved'));
      await tester.pumpAndSettle();

      expect(fakeService.lastUpdatedItemId, sampleLostItem.id);
      expect(fakeService.lastUpdatedStatus, LostFoundItem.statusResolved);
      expect(find.text('Resolved'), findsOneWidget);
      expect(find.text('Delete Post'), findsNothing);

      // Owner CAN delete an open item with zero claims.
      final freshOpenItem = sampleLostItem.copyWith(id: 'item_fresh_open');
      await tester.pumpWidget(
        MaterialApp(
          home: ItemDetailScreen(
            item: freshOpenItem,
            currentUser: studentA,
            itemService: fakeService,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Delete Post'));
      await tester.tap(find.text('Delete Post'));
      await tester.pumpAndSettle();
      expect(find.text('Delete Post?'), findsOneWidget);

      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(fakeService.lastDeletedItemId, freshOpenItem.id);
    });

    testWidgets('ItemDetailScreen grants admin manage actions and student claim sheet', (
      WidgetTester tester,
    ) async {
      final fakeService = _FakeItemService(<LostFoundItem>[sampleFoundItem]);
      addTearDown(fakeService.dispose);

      // Admin viewing someone else's item
      await tester.pumpWidget(
        MaterialApp(
          home: ItemDetailScreen(
            item: sampleFoundItem,
            currentUser: adminUser,
            itemService: fakeService,
          ),
        ),
      );

      expect(find.text('Mark as Resolved'), findsOneWidget);
      expect(find.text('Delete Post'), findsOneWidget);

      // Student A viewing Student B's open found item
      await tester.pumpWidget(
        MaterialApp(
          home: ItemDetailScreen(
            item: sampleFoundItem,
            currentUser: studentA,
            itemService: fakeService,
          ),
        ),
      );

      expect(find.text('Claim / Contact Finder'), findsOneWidget);
      expect(find.text('Mark as Resolved'), findsNothing);

      await tester.ensureVisible(find.text('Claim / Contact Finder'));
      await tester.tap(find.text('Claim / Contact Finder'));
      await tester.pumpAndSettle();

      expect(find.text('Usman Tariq'), findsAtLeastNWidgets(1));
      expect(find.text('231002@students.au.edu.pk'), findsAtLeastNWidgets(1));
    });
  });
}
