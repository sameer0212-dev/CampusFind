import 'package:campusfind/models/app_user.dart';
import 'package:campusfind/models/lost_found_item.dart';
import 'package:campusfind/screens/item_detail_screen.dart';
import 'package:campusfind/screens/student_home_screen.dart';
import 'package:campusfind/screens/theme_studio_screen.dart';
import 'package:campusfind/services/auth_service.dart';
import 'package:campusfind/services/item_service.dart';
import 'package:campusfind/theme/app_themes.dart';
import 'package:campusfind/theme/campus_theme_definition.dart';
import 'package:campusfind/theme/campus_theme_tokens.dart';
import 'package:campusfind/theme/theme_controller.dart';
import 'package:campusfind/theme/theme_registry.dart';
import 'package:campusfind/widgets/theme_switcher_button.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SampleItemService extends ItemService {
  _SampleItemService();

  static final List<LostFoundItem> _items = <LostFoundItem>[
    LostFoundItem(
      id: 'item-1',
      type: LostFoundItem.typeLost,
      title: 'Black Dell Charger',
      description: 'Left in C-Block Lab 3 after DBMS lecture.',
      category: 'Electronics',
      campusLocation: 'C-Block',
      incidentDate: DateTime(2026, 10, 15, 11, 30),
      status: LostFoundItem.statusOpen,
      postedByUid: 'uid-1',
      postedByName: 'Ayesha Khan',
      postedByEmail: '231001@students.au.edu.pk',
      createdAt: DateTime(2026, 10, 15, 12),
    ),
    LostFoundItem(
      id: 'item-2',
      type: LostFoundItem.typeFound,
      title: 'Blue Casio Calculator',
      description: 'Found near Central Library reading hall.',
      category: 'Electronics',
      campusLocation: 'Library',
      incidentDate: DateTime(2026, 10, 16, 9, 0),
      status: LostFoundItem.statusOpen,
      postedByUid: 'uid-2',
      postedByName: 'Bilal Ahmed',
      postedByEmail: '231002@students.au.edu.pk',
      createdAt: DateTime(2026, 10, 16, 10),
    ),
  ];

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
    final matching = _items.where((item) {
      if (type != null && item.type != type) return false;
      if (status != null && item.status != status) return false;
      return true;
    }).toList();
    return ItemPageResult(
      items: matching,
      hasMore: false,
      lastDocument: null,
    );
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    ThemeRegistry.installFallbackTokens();
  });

  group('CampusFind Registry-Based Theme Studio', () {
    test('registers 4 unique themes including temporary Naruto theme', () {
      final themes = ThemeRegistry.themes;
      final ids = themes.map((t) => t.id).toSet();

      expect(themes.length, 4);
      expect(ids.length, themes.length);
      expect(ids, containsAll(<String>[
        'web_slinger',
        'doomsday',
        'dark_knight',
        'hidden_leaf',
      ]));

      for (final definition in themes) {
        final composed = AppThemes.compose(definition);
        final tokens = composed.extension<CampusThemeTokens>();
        expect(tokens, isNotNull);
        expect(tokens!.themeId, definition.id);
        expect(tokens.themeShortName, definition.shortName);
        expect(tokens.patternPainterBuilder, isNotNull);
        expect(tokens.assets.emblemAsset, isNotNull);
        expect(tokens.assets.heroAsset, isNotNull);
        expect(tokens.assets.emptyStateAsset, isNotNull);
        expect(tokens.assets.effectiveAuthArtwork, isNotNull);
        expect(tokens.assets.effectivePreviewArtwork, isNotNull);
        expect(tokens.assets.effectiveAiPanelArtwork, isNotNull);
        expect(tokens.assets.effectiveCardArtwork, isNotNull);
        expect(composed.brightness, definition.brightness);
      }

      expect(
        ThemeRegistry.findById('unknown_key').id,
        'web_slinger',
      );
      expect(
        ThemeRegistry.findById('hidden_leaf').name,
        'Naruto — Hidden Leaf',
      );
    });

    test('ThemeController persists, restores, and falls back safely', () async {
      final controller = ThemeController();
      await controller.load();
      expect(controller.activeThemeId, 'web_slinger');

      await controller.setTheme('doomsday');
      expect(controller.activeThemeId, 'doomsday');

      final reloaded = ThemeController();
      await reloaded.load();
      expect(reloaded.activeThemeId, 'doomsday');

      await reloaded.setTheme('hidden_leaf');
      final reloadedNaruto = ThemeController();
      await reloadedNaruto.load();
      expect(reloadedNaruto.activeThemeId, 'hidden_leaf');

      // Removed/unknown persisted theme falls back to default safely.
      SharedPreferences.setMockInitialValues(<String, Object>{
        ThemeController.storageKey: 'removed_theme_id',
      });
      final reloadedFallback = ThemeController();
      await reloadedFallback.load();
      expect(reloadedFallback.activeThemeId, ThemeRegistry.defaultTheme.id);
    });

    testWidgets('ThemeStudioScreen displays all 4 registered themes and switches live', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = ThemeController();
      await tester.pumpWidget(
        ThemeScope(
          controller: controller,
          child: ListenableBuilder(
            listenable: controller,
            builder: (context, _) => MaterialApp(
              theme: AppThemes.compose(controller.activeTheme),
              home: const ThemeStudioScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Spider-Man — Web Slinger'), findsOneWidget);
      expect(find.text('Avengers: Doomsday — Doomsday'), findsOneWidget);
      expect(find.text('Batman — Dark Knight'), findsOneWidget);
      expect(find.text('Naruto — Hidden Leaf'), findsOneWidget);
      expect(find.text('Currently Active'), findsOneWidget);

      await tester.tap(find.text('Avengers: Doomsday — Doomsday'));
      await tester.pumpAndSettle();
      expect(controller.activeThemeId, 'doomsday');

      await tester.tap(find.text('Batman — Dark Knight'));
      await tester.pumpAndSettle();
      expect(controller.activeThemeId, 'dark_knight');

      await tester.ensureVisible(find.text('Naruto — Hidden Leaf'));
      await tester.tap(find.text('Naruto — Hidden Leaf'));
      await tester.pumpAndSettle();
      expect(controller.activeThemeId, 'hidden_leaf');
      expect(tester.takeException(), isNull);
    });

    testWidgets('Custom theme registered at runtime appears automatically', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final base = ThemeRegistry.defaultTheme;
      final customTheme = CampusThemeDefinition(
        id: 'custom_emerald',
        name: 'Emerald — Campus Mint',
        shortName: 'Campus Mint',
        subtitle: 'Fresh • Calm • Clear',
        description: 'Injected test theme verifying zero UI coupling.',
        icon: Icons.eco_rounded,
        swatchColors: const <Color>[
          Color(0xFF059669),
          Color(0xFF064E3B),
          Color(0xFF34D399),
          Color(0xFFF0FDF4),
        ],
        colorScheme: base.colorScheme.copyWith(primary: const Color(0xFF059669)),
        scaffoldBackground: const Color(0xFFF0FDF4),
        tokens: base.tokens.copyWith(
          themeId: 'custom_emerald',
          themeShortName: 'Campus Mint',
        ),
      );

      final controller = ThemeController(
        availableThemes: <CampusThemeDefinition>[
          ...ThemeRegistry.themes,
          customTheme,
        ],
      );

      await tester.pumpWidget(
        ThemeScope(
          controller: controller,
          child: ListenableBuilder(
            listenable: controller,
            builder: (context, _) => MaterialApp(
              theme: AppThemes.compose(controller.activeTheme),
              home: const ThemeStudioScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Emerald — Campus Mint'), findsOneWidget);
      await tester.ensureVisible(find.text('Emerald — Campus Mint'));
      await tester.tap(find.text('Emerald — Campus Mint'));
      await tester.pumpAndSettle();

      expect(controller.activeThemeId, 'custom_emerald');
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'ThemeSwitcherButton opens compact dropdown dynamically without navigating and persists selection',
      (WidgetTester tester) async {
        final controller = ThemeController();
        final student = AppUser(
          uid: 'uid-1',
          email: '231001@students.au.edu.pk',
          displayName: 'Ayesha Khan',
          photoUrl: null,
          campus: AppUser.defaultCampus,
          role: UserRole.student,
        );

        for (final size in <Size>[
          const Size(1280, 820), // Desktop
          const Size(820, 1024), // Tablet
          const Size(390, 844), // Mobile
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            ThemeScope(
              controller: controller,
              child: ListenableBuilder(
                listenable: controller,
                builder: (context, _) => MaterialApp(
                  theme: AppThemes.compose(controller.activeTheme),
                  home: StudentHomeScreen(
                    user: student,
                    authService: AuthService(),
                    itemService: _SampleItemService(),
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));

          // Open dropdown via palette icon
          expect(find.byType(ThemeSwitcherButton), findsOneWidget);
          await tester.tap(find.byType(ThemeSwitcherButton));
          await tester.pumpAndSettle();

          // Must NOT navigate to ThemeStudioScreen
          expect(find.byType(ThemeStudioScreen), findsNothing);
          expect(find.text('APPEARANCE'), findsOneWidget);
          expect(find.text('Spider-Man — Web Slinger'), findsOneWidget);
          expect(find.text('Avengers: Doomsday — Doomsday'), findsOneWidget);
          expect(find.text('Batman — Dark Knight'), findsOneWidget);
          expect(find.text('Naruto — Hidden Leaf'), findsOneWidget);

          // Dismiss by tapping outside
          await tester.tapAt(const Offset(10, 10));
          await tester.pumpAndSettle();
          expect(find.text('APPEARANCE'), findsNothing);
          expect(tester.takeException(), isNull);
        }

        // Select Doomsday and verify instant switch + checkmark + close + persistence
        tester.view.physicalSize = const Size(1280, 820);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.tap(find.byType(ThemeSwitcherButton));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Avengers: Doomsday — Doomsday'));
        await tester.pumpAndSettle();

        expect(controller.activeThemeId, 'doomsday');
        expect(find.text('APPEARANCE'), findsNothing); // auto-closed
        expect(find.byType(ThemeStudioScreen), findsNothing);

        final reloaded = ThemeController();
        await reloaded.load();
        expect(reloaded.activeThemeId, 'doomsday');

        // Reopen and confirm checkmark is rendered once for active theme
        await tester.tap(find.byType(ThemeSwitcherButton));
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.check_rounded), findsOneWidget);
        await tester.tap(find.text('Naruto — Hidden Leaf'));
        await tester.pumpAndSettle();
        expect(controller.activeThemeId, 'hidden_leaf');
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Full-width dashboard shows no auto-selected details and opens dedicated ItemDetailScreen across all 4 themes',
      (WidgetTester tester) async {
        final student = AppUser(
          uid: 'uid-1',
          email: '231001@students.au.edu.pk',
          displayName: 'Ayesha Khan',
          photoUrl: null,
          campus: AppUser.defaultCampus,
          role: UserRole.student,
        );

        final viewports = <Size>[
          const Size(1280, 820), // Desktop
          const Size(820, 1024), // Tablet
          const Size(390, 844), // Mobile
        ];

        for (final size in viewports) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            MaterialApp(
              theme: AppThemes.compose(ThemeRegistry.defaultTheme),
              home: StudentHomeScreen(
                user: student,
                authService: AuthService(),
                itemService: _SampleItemService(),
              ),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));

          // No split panel or auto-selected item details on initial load.
          expect(find.text('Find what matters.'), findsOneWidget);
          expect(find.byType(ItemDetailPanel), findsNothing);
          expect(find.text('AI Smart Matches'), findsNothing);
          expect(find.text('Black Dell Charger'), findsOneWidget);
          expect(find.text('Blue Casio Calculator'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }

        // Desktop interactive flow: switch tabs, search, open item, press Back.
        tester.view.physicalSize = const Size(1280, 820);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        for (final definition in ThemeRegistry.themes) {
          await tester.pumpWidget(
            MaterialApp(
              key: ValueKey<String>(definition.id),
              theme: AppThemes.compose(definition),
              home: StudentHomeScreen(
                user: student,
                authService: AuthService(),
                itemService: _SampleItemService(),
              ),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));

          // Switching tabs must NOT auto-select any item.
          await tester.tap(find.text('Lost'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));
          expect(find.byType(ItemDetailScreen), findsNothing);
          expect(find.byType(ItemDetailPanel), findsNothing);
          expect(find.text('Black Dell Charger'), findsOneWidget);
          expect(find.text('Blue Casio Calculator'), findsNothing);

          // Apply search & Open only filter before opening detail screen.
          await tester.enterText(find.byType(TextField), 'Dell');
          await tester.pump();
          await tester.tap(find.text('Open only'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));

          // Clicking card pushes dedicated full-screen ItemDetailScreen.
          await tester.tap(find.text('Black Dell Charger'));
          await tester.pumpAndSettle();

          expect(find.byType(ItemDetailScreen), findsOneWidget);
          expect(find.text('AI Smart Matches'), findsOneWidget);
          expect(find.byTooltip('Back'), findsOneWidget);
          // Listing dashboard is no longer visible side-by-side.
          expect(find.text('Find what matters.'), findsNothing);

          // Pressing Back returns to dashboard with tab, search, and filter preserved.
          await tester.tap(find.byTooltip('Back'));
          await tester.pumpAndSettle();

          expect(find.byType(ItemDetailScreen), findsNothing);
          expect(find.byType(ItemDetailPanel), findsNothing);
          expect(find.text('Find what matters.'), findsOneWidget);
          expect(find.text('Black Dell Charger'), findsOneWidget);
          expect(find.text('Blue Casio Calculator'), findsNothing);

          final searchField = tester.widget<TextField>(find.byType(TextField));
          expect(searchField.controller?.text, 'Dell');
          final openChip = tester.widget<FilterChip>(
            find.widgetWithText(FilterChip, 'Open only'),
          );
          expect(openChip.selected, isTrue);
          expect(tester.takeException(), isNull);
        }
      },
    );
  });
}
