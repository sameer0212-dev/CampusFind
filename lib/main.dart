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
const String _appCheckAndroidProvider = String.fromEnvironment(
  'APPCHECK_ANDROID_PROVIDER',
  defaultValue: 'playIntegrity',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Activate App Check on mobile (unless explicitly skipped on Android via
  // APPCHECK_ANDROID_PROVIDER=skip), and on web in debug mode or when
  // RECAPTCHA_WEB_SITE_KEY is provided.
  try {
    final bool isAndroid =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    final String androidMode = _appCheckAndroidProvider.trim().toLowerCase();
    final bool skipAndroid = isAndroid && androidMode == 'skip';

    if (skipAndroid) {
      debugPrint(
        '[main] App Check skipped on Android (APPCHECK_ANDROID_PROVIDER=skip).',
      );
    } else if (!kIsWeb || _recaptchaWebSiteKey.isNotEmpty || kDebugMode) {
      final WebProvider? webProvider = kIsWeb
          ? (_recaptchaWebSiteKey.isNotEmpty
                ? ReCaptchaEnterpriseProvider(_recaptchaWebSiteKey)
                : (kDebugMode
                      ? ReCaptchaV3Provider(
                          '6LeIxAcTAAAAAJcZVRqyHh71UMIEGNQ_MXjiZKhI',
                        )
                      : null))
          : null;

      final AndroidAppCheckProvider androidProvider = switch (androidMode) {
        'debug' => const AndroidDebugProvider(),
        _ => kDebugMode
            ? const AndroidDebugProvider()
            : const AndroidPlayIntegrityProvider(),
      };

      await FirebaseAppCheck.instance.activate(
        providerWeb: webProvider,
        providerAndroid: androidProvider,
        providerApple: kDebugMode
            ? const AppleDebugProvider()
            : const AppleAppAttestWithDeviceCheckFallbackProvider(),
      );
      debugPrint(
        '[main] App Check activated (kIsWeb=$kIsWeb, kDebugMode=$kDebugMode, '
        'webProvider=${webProvider?.runtimeType}, '
        'androidProvider=${androidProvider.runtimeType}, '
        'hasRecaptchaKey=${_recaptchaWebSiteKey.isNotEmpty})',
      );
    } else {
      debugPrint(
        '[main] App Check skipped on web release (RECAPTCHA_WEB_SITE_KEY not set).',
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
