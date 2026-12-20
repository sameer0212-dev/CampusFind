import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'campus_theme_definition.dart';
import 'theme_registry.dart';

/// Reactive controller managing the active CampusFind Theme Studio selection.
///
/// Backed by [ThemeRegistry] (or an injected [availableThemes] list for tests),
/// so adding or removing themes never requires modifying controller logic.
/// Theme preference is stored strictly on-device via [SharedPreferences].
class ThemeController extends ChangeNotifier {
  ThemeController({
    List<CampusThemeDefinition>? availableThemes,
    String? initialThemeId,
  }) : _availableThemes = List<CampusThemeDefinition>.unmodifiable(
         availableThemes ?? ThemeRegistry.themes,
       ),
       assert(
         (availableThemes ?? ThemeRegistry.themes).isNotEmpty,
         'ThemeController requires at least one registered theme.',
       ) {
    _activeThemeId = ThemeRegistry.findById(
      initialThemeId,
      availableThemes: _availableThemes,
    ).id;
  }

  static const String storageKey = 'campusfind.selected_theme';

  final List<CampusThemeDefinition> _availableThemes;
  late String _activeThemeId;
  bool _isLoaded = false;

  /// All registered themes available for selection.
  List<CampusThemeDefinition> get availableThemes => _availableThemes;

  /// ID of the currently active theme.
  String get activeThemeId => _activeThemeId;

  /// Full [CampusThemeDefinition] of the currently active theme.
  CampusThemeDefinition get activeTheme => ThemeRegistry.findById(
    _activeThemeId,
    availableThemes: _availableThemes,
  );

  bool get isLoaded => _isLoaded;

  /// Loads the persisted theme preference if available, falling back safely
  /// to the registry default when unset or if a theme was unregistered.
  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getString(storageKey);
      final resolved = ThemeRegistry.findById(
        stored,
        availableThemes: _availableThemes,
      );
      _isLoaded = true;
      _activeThemeId = resolved.id;
      notifyListeners();
    } catch (e) {
      debugPrint('[ThemeController.load] Could not read theme preference: $e');
      _isLoaded = true;
    }
  }

  /// Applies the theme matching [themeId] immediately and persists it locally.
  Future<void> setTheme(String themeId) async {
    final resolved = ThemeRegistry.findById(
      themeId,
      availableThemes: _availableThemes,
    );
    if (_activeThemeId == resolved.id) return;
    _activeThemeId = resolved.id;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(storageKey, resolved.id);
    } catch (e) {
      debugPrint(
        '[ThemeController.setTheme] Could not persist theme preference: $e',
      );
    }
  }
}

/// Provides the app-level [ThemeController] down the widget tree.
class ThemeScope extends InheritedNotifier<ThemeController> {
  const ThemeScope({
    super.key,
    required ThemeController controller,
    required super.child,
  }) : super(notifier: controller);

  static ThemeController? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<ThemeScope>()?.notifier;
  }

  static ThemeController of(BuildContext context) {
    final controller = maybeOf(context);
    assert(
      controller != null,
      'ThemeScope.of(context) called without a ThemeScope ancestor.',
    );
    return controller!;
  }
}
