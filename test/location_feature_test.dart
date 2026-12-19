import 'dart:convert';
import 'dart:typed_data';

import 'package:campusfind/models/app_user.dart';
import 'package:campusfind/models/item_location.dart';
import 'package:campusfind/models/lost_found_item.dart';
import 'package:campusfind/screens/item_detail_screen.dart';
import 'package:campusfind/screens/report_item_screen.dart';
import 'package:campusfind/services/item_service.dart';
import 'package:campusfind/services/location_service.dart';
import 'package:campusfind/widgets/item_location_widgets.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

/// 1x1 transparent PNG so widget tests render [FlutterMap] completely offline.
final Uint8List _transparentPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

class _OfflineTestTileProvider extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    return MemoryImage(_transparentPng);
  }
}

class _CapturingItemService extends Fake implements ItemService {
  LostFoundItem? lastCreated;

  @override
  Future<LostFoundItem> createItem(
    LostFoundItem item, {
    XFile? imageFile,
    String? verificationQuestion,
    String? verificationAnswer,
  }) async {
    lastCreated = item.copyWith(id: 'created_1');
    return lastCreated!;
  }
}

Position _fakePosition(double lat, double lng) => Position(
  latitude: lat,
  longitude: lng,
  timestamp: DateTime(2026, 12, 19, 12, 0),
  accuracy: 5,
  altitude: 500,
  altitudeAccuracy: 5,
  heading: 0,
  headingAccuracy: 0,
  speed: 0,
  speedAccuracy: 0,
);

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

  const sampleLocation = ItemLocation(
    latitude: 33.7142,
    longitude: 73.0251,
    label: 'Air University Library',
  );

  final itemWithoutLocation = LostFoundItem(
    id: 'item_legacy',
    type: LostFoundItem.typeFound,
    title: 'Black Umbrella',
    description: 'Left outside A-Block entrance.',
    category: 'Accessories',
    campusLocation: 'A-Block',
    incidentDate: DateTime(2026, 12, 18, 9, 0),
    status: LostFoundItem.statusOpen,
    postedByUid: studentB.uid,
    postedByName: studentB.displayName,
    postedByEmail: studentB.email,
  );

  final itemWithLocation = itemWithoutLocation.copyWith(
    id: 'item_with_pin',
    location: sampleLocation,
  );

  group('ItemLocation model & LostFoundItem compatibility', () {
    test('fromMap parses valid coordinates, label, and Timestamp', () {
      final captured = DateTime(2026, 12, 19, 10, 30);
      final parsed = ItemLocation.fromMap(<String, dynamic>{
        'latitude': 33.7142,
        'longitude': 73.0251,
        'label': '  Air University Library  ',
        'capturedAt': Timestamp.fromDate(captured),
      });

      expect(parsed, isNotNull);
      expect(parsed!.latitude, 33.7142);
      expect(parsed.longitude, 73.0251);
      expect(parsed.label, 'Air University Library');
      expect(parsed.capturedAt, captured);
      expect(parsed.isValid, isTrue);
    });

    test('fromMap safely rejects missing, NaN, or out-of-range values', () {
      expect(ItemLocation.fromMap(null), isNull);
      expect(ItemLocation.fromMap('invalid'), isNull);
      expect(
        ItemLocation.fromMap(<String, dynamic>{'latitude': 95.0, 'longitude': 73.0}),
        isNull,
      );
      expect(
        ItemLocation.fromMap(<String, dynamic>{'latitude': 33.7, 'longitude': -190.0}),
        isNull,
      );
      expect(
        ItemLocation.fromMap(<String, dynamic>{
          'latitude': double.nan,
          'longitude': 73.0,
        }),
        isNull,
      );
    });

    test('LostFoundItem.toFirestore omits location when absent and includes it when set', () {
      final withoutLoc = itemWithoutLocation.toFirestore();
      expect(withoutLoc.containsKey('location'), isFalse);

      final withLoc = itemWithLocation.toFirestore();
      expect(withLoc.containsKey('location'), isTrue);
      final locMap = withLoc['location'] as Map<String, dynamic>;
      expect(locMap['latitude'], 33.7142);
      expect(locMap['longitude'], 73.0251);
      expect(locMap['label'], 'Air University Library');
      expect(locMap['capturedAt'], isA<FieldValue>());
    });
  });

  group('LocationService', () {
    test('returns current GPS location when service enabled and permission granted', () async {
      final service = LocationService(
        isServiceEnabled: () async => true,
        checkPermission: () async => LocationPermission.whileInUse,
        getPosition: () async => _fakePosition(33.7145, 73.0249),
      );

      final loc = await service.getCurrentLocation(defaultLabel: 'Library');
      expect(loc.latitude, 33.7145);
      expect(loc.longitude, 73.0249);
      expect(loc.label, 'Library');
      expect(loc.capturedAt, isNotNull);
    });

    test('throws friendly LocationFailure when GPS disabled or permission denied', () async {
      final disabledService = LocationService(
        isServiceEnabled: () async => false,
      );
      await expectLater(
        disabledService.getCurrentLocation,
        throwsA(
          isA<LocationFailure>().having((e) => e.code, 'code', 'service-disabled'),
        ),
      );

      final deniedService = LocationService(
        isServiceEnabled: () async => true,
        checkPermission: () async => LocationPermission.denied,
        requestPermission: () async => LocationPermission.denied,
      );
      await expectLater(
        deniedService.getCurrentLocation,
        throwsA(
          isA<LocationFailure>().having((e) => e.code, 'code', 'permission-denied'),
        ),
      );

      final deniedForeverService = LocationService(
        isServiceEnabled: () async => true,
        checkPermission: () async => LocationPermission.deniedForever,
      );
      await expectLater(
        deniedForeverService.getCurrentLocation,
        throwsA(
          isA<LocationFailure>().having(
            (e) => e.code,
            'code',
            'permission-denied-forever',
          ),
        ),
      );
    });

    test('builds valid Google Maps search and directions URIs and launches externally', () async {
      Uri? launchedUri;
      LaunchMode? launchedMode;
      final service = LocationService(
        launchExternalUrl: (uri, mode) async {
          launchedUri = uri;
          launchedMode = mode;
          return true;
        },
      );

      await service.openInGoogleMaps(sampleLocation, directions: false);
      expect(launchedMode, LaunchMode.externalApplication);
      expect(launchedUri?.host, 'www.google.com');
      expect(launchedUri?.path, '/maps/search/');
      expect(launchedUri?.queryParameters['query'], '33.714200,73.025100');

      await service.openInGoogleMaps(sampleLocation, directions: true);
      expect(launchedUri?.path, '/maps/dir/');
      expect(launchedUri?.queryParameters['destination'], '33.714200,73.025100');
    });
  });

  group('OpenStreetMap (flutter_map) UI widgets & integration', () {
    testWidgets('LocationPickerScreen renders OSM TileLayer with attribution, valid User-Agent, and GPS marker', (
      WidgetTester tester,
    ) async {
      ItemLocation? picked;

      final service = LocationService(
        isServiceEnabled: () async => true,
        checkPermission: () async => LocationPermission.whileInUse,
        getPosition: () async => _fakePosition(33.7155, 73.0266),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  picked = await showLocationPickerScreen(
                    context,
                    defaultLabel: 'Library',
                    locationService: service,
                    tileProvider: _OfflineTestTileProvider(),
                  );
                },
                child: const Text('Open Picker'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Picker'));
      await tester.pumpAndSettle();

      expect(find.byType(FlutterMap), findsOneWidget);
      final tileLayer = tester.widget<TileLayer>(find.byType(TileLayer));
      expect(tileLayer.urlTemplate, osmTileUrlTemplate);
      expect(
        tileLayer.tileProvider.headers['User-Agent'],
        'flutter_map ($osmUserAgentPackageName)',
      );
      expect(find.textContaining('OpenStreetMap contributors'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('selected_location_marker')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('current_location_marker')),
        findsNothing,
      );

      await tester.tap(find.text('Use My Current Location'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('current_location_marker')),
        findsOneWidget,
      );
      expect(find.textContaining('33.71550, 73.02660'), findsOneWidget);

      await tester.tap(find.text('Confirm Location'));
      await tester.pumpAndSettle();

      expect(picked, isNotNull);
      expect(picked!.latitude, closeTo(33.7155, 0.0001));
      expect(picked!.longitude, closeTo(73.0266, 0.0001));
      expect(picked!.label, 'Library');
    });

    testWidgets('LocationPickerScreen supports tapping the map to move the selected pin and updating the label', (
      WidgetTester tester,
    ) async {
      ItemLocation? picked;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  picked = await showLocationPickerScreen(
                    context,
                    tileProvider: _OfflineTestTileProvider(),
                  );
                },
                child: const Text('Open Picker'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Picker'));
      await tester.pumpAndSettle();

      final mapFinder = find.byType(FlutterMap);
      final topLeft = tester.getTopLeft(mapFinder);
      // Tap offset away from center so coordinates definitely move from default.
      await tester.tapAt(topLeft + const Offset(120, 120));
      // Allow flutter_map's double-tap disambiguation timer to fire onTap.
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Location Label (Optional)'),
        'C-Block Stairs',
      );
      await tester.tap(find.text('Confirm Location'));
      await tester.pumpAndSettle();

      expect(picked, isNotNull);
      expect(picked!.label, 'C-Block Stairs');
      final movedDistance =
          (picked!.latitude - ItemLocation.defaultLatitude).abs() +
          (picked!.longitude - ItemLocation.defaultLongitude).abs();
      expect(movedDistance, greaterThan(0.0001));
    });

    testWidgets('LocationPickerScreen shows friendly error when permission denied and keeps manual confirmation active', (
      WidgetTester tester,
    ) async {
      final deniedService = LocationService(
        isServiceEnabled: () async => true,
        checkPermission: () async => LocationPermission.denied,
        requestPermission: () async => LocationPermission.denied,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: LocationPickerScreen(
            locationService: deniedService,
            tileProvider: _OfflineTestTileProvider(),
          ),
        ),
      );

      await tester.tap(find.text('Use My Current Location'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Location permission was denied'), findsOneWidget);
      expect(find.text('Confirm Location'), findsOneWidget);
    });

    testWidgets('ReportItemScreen shows optional Add Location on Map and submits cleanly without location', (
      WidgetTester tester,
    ) async {
      final capturingService = _CapturingItemService();
      await tester.pumpWidget(
        MaterialApp(
          home: ReportItemScreen(
            currentUser: studentA,
            itemService: capturingService,
          ),
        ),
      );

      expect(find.text('Map Pin (Optional)'), findsOneWidget);
      expect(find.text('Add Location on Map'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Item Title'),
        'Blue Water Bottle',
      );
      await tester.tap(find.text('Category'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Other').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Campus Location'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('A-Block').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Description'),
        'Steel bottle left near reading tables.',
      );

      await tester.ensureVisible(find.text('Submit Report'));
      await tester.tap(find.text('Submit Report'));
      await tester.pumpAndSettle();

      expect(capturingService.lastCreated, isNotNull);
      expect(capturingService.lastCreated!.location, isNull);
    });

    testWidgets('ItemDetailScreen hides map card for legacy items', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: ItemDetailScreen(
            item: itemWithoutLocation,
            currentUser: studentA,
            itemService: _CapturingItemService(),
          ),
        ),
      );
      expect(find.text('Pinned Map Location'), findsNothing);
      expect(find.text('Open in Google Maps'), findsNothing);
      expect(find.byType(FlutterMap), findsNothing);
    });

    testWidgets('ItemLocationPreviewCard renders OSM FlutterMap, marker, attribution, and external Google Maps buttons', (
      WidgetTester tester,
    ) async {
      Uri? openedUri;
      final fakeLocationService = LocationService(
        launchExternalUrl: (uri, _) async {
          openedUri = uri;
          return true;
        },
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ItemLocationPreviewCard(
              location: sampleLocation,
              itemTitle: itemWithLocation.title,
              locationService: fakeLocationService,
              tileProvider: _OfflineTestTileProvider(),
            ),
          ),
        ),
      );

      expect(find.text('Pinned Map Location'), findsOneWidget);
      expect(find.text('Air University Library'), findsOneWidget);
      expect(find.text('33.71420, 73.02510'), findsOneWidget);
      expect(find.byType(FlutterMap), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('item_location_marker')),
        findsOneWidget,
      );
      expect(find.textContaining('OpenStreetMap contributors'), findsOneWidget);

      await tester.tap(find.text('Open in Google Maps'));
      await tester.pumpAndSettle();
      expect(openedUri?.path, '/maps/search/');
      expect(openedUri?.queryParameters['query'], '33.714200,73.025100');

      await tester.tap(find.text('Directions'));
      await tester.pumpAndSettle();
      expect(openedUri?.path, '/maps/dir/');
      expect(openedUri?.queryParameters['destination'], '33.714200,73.025100');
    });
  });
}
