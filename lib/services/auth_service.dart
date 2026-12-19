import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../models/app_user.dart';
import 'user_service.dart';

export 'user_service.dart' show AuthFailure, DomainNotAllowedException;

/// Handles Google Sign-In, Firebase Auth, and `@students.au.edu.pk` domain checks.
class AuthService {
  AuthService({
    FirebaseAuth? firebaseAuth,
    GoogleSignIn? googleSignIn,
    UserService? userService,
    String? webClientId,
  }) : _firebaseAuthOverride = firebaseAuth,
       _googleSignInOverride = googleSignIn,
       _userServiceOverride = userService,
       _webClientIdOverride = webClientId;

  /// Default Web OAuth 2.0 client ID for Firebase project `campusfindapp-c3d0c`
  /// (from `android/app/google-services.json` `client_type: 3`).
  static const String defaultWebClientId =
      '673691153285-sgqtqq2jimqt7d48p25oknkrk5m5r1kr.apps.googleusercontent.com';

  final FirebaseAuth? _firebaseAuthOverride;
  final GoogleSignIn? _googleSignInOverride;
  final UserService? _userServiceOverride;
  final String? _webClientIdOverride;

  Future<void>? _googleInitFuture;
  StreamSubscription<GoogleSignInAuthenticationEvent>? _authEventsSubscription;

  final ValueNotifier<bool> _isProcessingNotifier = ValueNotifier<bool>(false);
  final StreamController<String> _authErrorController =
      StreamController<String>.broadcast();
  String? _lastError;

  FirebaseAuth get _firebaseAuth =>
      _firebaseAuthOverride ?? FirebaseAuth.instance;

  GoogleSignIn get _googleSignIn =>
      _googleSignInOverride ?? GoogleSignIn.instance;

  UserService get userService => _userService;
  late final UserService _userService = _userServiceOverride ?? UserService();

  /// Reactive stream of Firebase authentication state changes.
  Stream<User?> get authStateChanges => _firebaseAuth.authStateChanges();

  /// Currently signed-in Firebase user, if any.
  User? get currentUser => _firebaseAuth.currentUser;

  /// Whether an asynchronous sign-in verification (e.g. Web GIS callback) is
  /// currently in progress.
  ValueListenable<bool> get isProcessing => _isProcessingNotifier;

  /// Broadcast stream of authentication/domain errors emitted during async
  /// flows such as the Web GIS sign-in button callback.
  Stream<String> get authErrors => _authErrorController.stream;

  /// Most recent error recorded by [AuthService], if not yet cleared.
  String? get lastError => _lastError;

  /// Clears [lastError].
  void clearLastError() {
    _lastError = null;
  }

  /// True on mobile/desktop; false on Web where Google Identity Services
  /// renders its own sign-in button and emits events via authenticationEvents.
  bool get supportsAuthenticate {
    try {
      return _googleSignIn.supportsAuthenticate();
    } on UnimplementedError {
      return !kIsWeb;
    }
  }

  /// Validates that [email] (trimmed & lowercased) ends with
  /// `@students.au.edu.pk`.
  static bool isAllowedDomain(String? email) => AppUser.isAllowedEmail(email);

  /// Ensures `GoogleSignIn.instance.initialize()` is called once and awaited,
  /// and subscribes to `authenticationEvents` for stream-based flows (Web).
  Future<void> initialize() async {
    if (_googleInitFuture != null) {
      return _googleInitFuture!;
    }

    final String? effectiveClientId =
        _webClientIdOverride ??
        (kIsWeb
            ? const String.fromEnvironment(
                'GOOGLE_WEB_CLIENT_ID',
                defaultValue: defaultWebClientId,
              )
            : null);

    final Future<void> future = _googleSignIn
        .initialize(clientId: effectiveClientId)
        .then((_) {
          if (!supportsAuthenticate) {
            _authEventsSubscription ??= _googleSignIn.authenticationEvents
                .listen(
                  _handleAuthenticationEvent,
                  onError: _handleAuthenticationEventError,
                );
          }
        });

    _googleInitFuture = future;
    try {
      await future;
    } catch (e, st) {
      _googleInitFuture = null;
      debugPrint('[AuthService] GoogleSignIn.initialize failed: $e\n$st');
      _recordError('Google Sign-In initialization failed: $e');
      rethrow;
    }
  }

  /// Starts interactive Google Sign-In on platforms that support imperative
  /// `authenticate()` (Android, iOS, macOS).
  ///
  /// On Web, use the GIS button rendered on `SignInScreen` instead, which
  /// delivers sign-in events through `GoogleSignIn.instance.authenticationEvents`.
  Future<AppUser?> signInWithGoogle() async {
    await initialize();

    if (!supportsAuthenticate) {
      throw const AuthFailure(
        'On Web, please use the Google Sign-In button provided on screen.',
        code: 'use-web-sign-in-button',
      );
    }

    _isProcessingNotifier.value = true;
    clearLastError();

    try {
      final GoogleSignInAccount account;
      try {
        account = await _googleSignIn.authenticate(
          scopeHint: const <String>['email', 'profile'],
        );
      } on GoogleSignInException catch (e, st) {
        if (e.code == GoogleSignInExceptionCode.canceled) {
          return null;
        }
        debugPrint(
          '[AuthService] GoogleSignInException (${e.code.name}): '
          '${e.description}\n$st',
        );
        throw AuthFailure(
          _formatGoogleSignInError(e),
          code: e.code.name,
        );
      }

      return await _completeSignInWithAccount(account);
    } finally {
      _isProcessingNotifier.value = false;
    }
  }

  Future<void> _handleAuthenticationEvent(
    GoogleSignInAuthenticationEvent event,
  ) async {
    switch (event) {
      case GoogleSignInAuthenticationEventSignIn(:final user):
        await _processStreamSignIn(user);
      case GoogleSignInAuthenticationEventSignOut():
        _isProcessingNotifier.value = false;
    }
  }

  void _handleAuthenticationEventError(Object error, StackTrace stackTrace) {
    debugPrint(
      '[AuthService] authenticationEvents error: $error\n$stackTrace',
    );
    _isProcessingNotifier.value = false;
    if (error is GoogleSignInException) {
      if (error.code == GoogleSignInExceptionCode.canceled) {
        return;
      }
      _recordError(_formatGoogleSignInError(error));
    } else {
      _recordError('Google Sign-In error: $error');
    }
  }

  Future<void> _processStreamSignIn(GoogleSignInAccount account) async {
    _isProcessingNotifier.value = true;
    clearLastError();
    try {
      await _completeSignInWithAccount(account);
    } on DomainNotAllowedException catch (e) {
      debugPrint('[AuthService] Rejected non-AU account: ${account.email}');
      _recordError(e.message);
    } on AuthFailure catch (e, st) {
      debugPrint(
        '[AuthService] Stream sign-in AuthFailure (${e.code}): '
        '${e.message}\n$st',
      );
      _recordError(e.message);
    } catch (e, st) {
      debugPrint('[AuthService] Unexpected stream sign-in error: $e\n$st');
      _recordError('Google Sign-In failed: $e');
    } finally {
      _isProcessingNotifier.value = false;
    }
  }

  Future<AppUser> _completeSignInWithAccount(
    GoogleSignInAccount account,
  ) async {
    // Check the university domain before signing into Firebase or writing to Firestore.
    if (!isAllowedDomain(account.email)) {
      await signOut();
      throw const DomainNotAllowedException();
    }

    final String? idToken = account.authentication.idToken;
    String? accessToken;
    if (idToken == null && !_googleSignIn.authorizationRequiresUserInteraction()) {
      final GoogleSignInClientAuthorization? authorization = await account
          .authorizationClient
          .authorizationForScopes(const <String>['email', 'profile']);
      accessToken = authorization?.accessToken;
    }

    if (idToken == null && accessToken == null) {
      await signOut();
      throw const AuthFailure(
        'Could not obtain Google authentication tokens. Please try again.',
        code: 'missing-auth-tokens',
      );
    }

    final OAuthCredential credential = GoogleAuthProvider.credential(
      idToken: idToken,
      accessToken: accessToken,
    );

    final UserCredential userCredential;
    try {
      userCredential = await _firebaseAuth.signInWithCredential(credential);
    } on FirebaseAuthException catch (e, st) {
      debugPrint(
        '[AuthService] FirebaseAuthException (${e.code}): ${e.message}\n$st',
      );
      await signOut();
      throw AuthFailure(
        _formatFirebaseAuthError(e),
        code: e.code,
      );
    }

    final User? firebaseUser = userCredential.user;
    if (firebaseUser == null) {
      await signOut();
      throw const AuthFailure(
        'Authentication completed without a Firebase user.',
        code: 'missing-firebase-user',
      );
    }

    // Re-verify the Firebase user's email before any Firestore write.
    final String verifiedEmail = firebaseUser.email ?? account.email;
    if (!isAllowedDomain(verifiedEmail)) {
      await signOut();
      throw const DomainNotAllowedException();
    }

    return userService.syncUserProfile(
      firebaseUser,
      fallbackDisplayName: account.displayName,
      fallbackPhotoUrl: account.photoUrl,
    );
  }

  /// Signs out from both FirebaseAuth and GoogleSignIn.
  Future<void> signOut() async {
    Object? firstError;
    StackTrace? firstStack;

    try {
      await _firebaseAuth.signOut();
    } catch (e, st) {
      debugPrint('[AuthService] FirebaseAuth.signOut failed: $e\n$st');
      firstError = e;
      firstStack = st;
    }

    try {
      await initialize();
      await _googleSignIn.signOut();
    } catch (e, st) {
      debugPrint('[AuthService] GoogleSignIn.signOut failed: $e\n$st');
      firstError ??= e;
      firstStack ??= st;
    }

    if (firstError != null && firstStack != null) {
      Error.throwWithStackTrace(firstError, firstStack);
    }
  }

  void _recordError(String message) {
    _lastError = message;
    if (!_authErrorController.isClosed) {
      _authErrorController.add(message);
    }
  }

  static String _formatGoogleSignInError(GoogleSignInException e) {
    final description = e.description?.trim();
    if (description != null && description.isNotEmpty) {
      return 'Google Sign-In failed (${e.code.name}): $description';
    }
    return 'Google Sign-In failed (${e.code.name}).';
  }

  static String _formatFirebaseAuthError(FirebaseAuthException e) {
    return switch (e.code) {
      'operation-not-allowed' =>
        'Google Sign-In is not enabled in Firebase Authentication for this project.',
      'unauthorized-domain' =>
        'This domain${kIsWeb ? ' (${Uri.base.host})' : ''} is not authorized in Firebase Authentication.',
      'invalid-credential' =>
        'Google credentials were rejected by Firebase (${e.message ?? e.code}).',
      _ =>
        e.message != null && e.message!.trim().isNotEmpty
            ? 'Firebase authentication failed (${e.code}): ${e.message}'
            : 'Firebase authentication failed (${e.code}).',
    };
  }

  /// Releases stream resources if this service is manually disposed.
  void dispose() {
    unawaited(_authEventsSubscription?.cancel());
    _isProcessingNotifier.dispose();
    unawaited(_authErrorController.close());
  }
}
