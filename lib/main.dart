import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'firebase_options.dart';
import 'screens/auth_gate.dart';
import 'services/auth_service.dart';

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

  final authService = AuthService();
  try {
    await authService.initialize();
  } catch (e, st) {
    debugPrint('[main] AuthService.initialize failed: $e\n$st');
  }

  runApp(CampusFindApp(authService: authService));
}

/// Root widget that configures the Air University theme and starts AuthGate.
class CampusFindApp extends StatelessWidget {
  CampusFindApp({super.key, AuthService? authService})
    : authService = authService ?? AuthService();

  final AuthService authService;

  @override
  Widget build(BuildContext context) {
    const navyPrimary = Color(0xFF0B2545);
    const electricIndigo = Color(0xFF2563EB);
    const skyAccent = Color(0xFF0EA5E9);
    const softSurface = Color(0xFFF6F8FC);

    final baseScheme = ColorScheme.fromSeed(
      seedColor: navyPrimary,
      brightness: Brightness.light,
    );

    final colorScheme = baseScheme.copyWith(
      primary: navyPrimary,
      onPrimary: Colors.white,
      primaryContainer: const Color(0xFFDBEAFE),
      onPrimaryContainer: navyPrimary,
      secondary: electricIndigo,
      onSecondary: Colors.white,
      secondaryContainer: const Color(0xFFE0E7FF),
      onSecondaryContainer: const Color(0xFF1E3A8A),
      tertiary: skyAccent,
      onTertiary: Colors.white,
      tertiaryContainer: const Color(0xFFE0F2FE),
      onTertiaryContainer: const Color(0xFF0C4A6E),
      surface: softSurface,
      onSurface: const Color(0xFF0F172A),
      onSurfaceVariant: const Color(0xFF475569),
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: const Color(0xFFF1F5FB),
      surfaceContainer: const Color(0xFFE9EFF8),
      surfaceContainerHigh: const Color(0xFFE2E8F3),
      surfaceContainerHighest: const Color(0xFFD9E2EF),
      outlineVariant: const Color(0xFFDCE3EE),
    );

    return MaterialApp(
      title: 'CampusFind',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: colorScheme,
        scaffoldBackgroundColor: softSurface,
        appBarTheme: AppBarTheme(
          centerTitle: false,
          elevation: 0,
          scrolledUnderElevation: 0.5,
          backgroundColor: Colors.white.withValues(alpha: 0.92),
          foregroundColor: colorScheme.onSurface,
          surfaceTintColor: Colors.transparent,
          shape: Border(
            bottom: BorderSide(color: colorScheme.outlineVariant),
          ),
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          color: colorScheme.surfaceContainerLowest,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: colorScheme.outlineVariant),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: colorScheme.surfaceContainerLowest,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 14,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: colorScheme.outlineVariant),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: colorScheme.outlineVariant),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: electricIndigo, width: 1.6),
          ),
        ),
        chipTheme: ChipThemeData(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            textStyle: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            side: BorderSide(color: colorScheme.outlineVariant),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            textStyle: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        segmentedButtonTheme: SegmentedButtonThemeData(
          style: ButtonStyle(
            shape: WidgetStatePropertyAll<OutlinedBorder>(
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            side: WidgetStatePropertyAll<BorderSide>(
              BorderSide(color: colorScheme.outlineVariant),
            ),
          ),
        ),
        snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          backgroundColor: navyPrimary,
          contentTextStyle: const TextStyle(color: Colors.white),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      home: AuthGate(authService: authService),
    );
  }
}