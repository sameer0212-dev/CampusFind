import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'firebase_options.dart';
import 'screens/auth_gate.dart';
import 'services/auth_service.dart';
import 'theme/app_themes.dart';
import 'theme/theme_controller.dart';
import 'theme/theme_registry.dart';

const String _recaptchaWebSiteKey = String.fromEnvironment(
  'RECAPTCHA_WEB_SITE_KEY',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Activate App Check on mobile, or on web when a reCAPTCHA site key is passed.
  try {
    if (!kIsWeb || _recaptchaWebSiteKey.isNotEmpty) {
      await FirebaseAppCheck.instance.activate(
        providerWeb: _recaptchaWebSiteKey.isNotEmpty
            ? ReCaptchaEnterpriseProvider(_recaptchaWebSiteKey)
            : null,
        providerAndroid: kDebugMode
            ? const AndroidDebugProvider()
            : const AndroidPlayIntegrityProvider(),
        providerApple: kDebugMode
            ? const AppleDebugProvider()
            : const AppleAppAttestWithDeviceCheckFallbackProvider(),
      );
    }
  } catch (e, st) {
    debugPrint('[main] FirebaseAppCheck.activate failed: $e\n$st');
  }

  ThemeRegistry.installFallbackTokens();

  final themeController = ThemeController();
  await themeController.load();

  final authService = AuthService();
  try {
    await authService.initialize();
  } catch (e, st) {
    debugPrint('[main] AuthService.initialize failed: $e\n$st');
  }

  runApp(
    CampusFindApp(
      authService: authService,
      themeController: themeController,
    ),
  );
}

/// Root widget that configures the CampusFind Theme Studio and starts AuthGate.
class CampusFindApp extends StatefulWidget {
  CampusFindApp({
    super.key,
    AuthService? authService,
    this.themeController,
  }) : authService = authService ?? AuthService();

  final AuthService authService;
  final ThemeController? themeController;

  @override
  State<CampusFindApp> createState() => _CampusFindAppState();
}

class _CampusFindAppState extends State<CampusFindApp> {
  late final ThemeController _themeController;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    if (widget.themeController != null) {
      _themeController = widget.themeController!;
      _ownsController = false;
    } else {
      _themeController = ThemeController();
      _ownsController = true;
      _themeController.load();
    }
  }

  @override
  void dispose() {
    if (_ownsController) {
      _themeController.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ThemeScope(
      controller: _themeController,
      child: ListenableBuilder(
        listenable: _themeController,
        builder: (context, _) {
          final activeTheme = _themeController.activeTheme;
          final reduceMotion =
              MediaQuery.maybeDisableAnimationsOf(context) ?? false;

          return MaterialApp(
            title: 'CampusFind',
            debugShowCheckedModeBanner: false,
            theme: AppThemes.compose(activeTheme),
            themeAnimationDuration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 320),
            themeAnimationCurve: Curves.easeInOutCubic,
            home: AuthGate(authService: widget.authService),
          );
        },
      ),
    );
  }
}
