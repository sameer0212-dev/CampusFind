import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/auth_service.dart';
import '../theme/campus_theme_tokens.dart';
import '../theme/theme_decorations.dart';
import 'role_home_widgets.dart';
import 'sign_in_screen.dart';
import 'staff_dashboard_screen.dart';
import 'student_home_screen.dart';

/// Routes between Sign-In, Student Home, and Staff Dashboard based on auth & role.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key, required this.authService});

  final AuthService authService;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  String? _rejectedUid;
  String? _rejectedDomainError;
  String? _ensuringProfileUid;
  bool _profileSyncFailed = false;

  void _rejectNonUniversityUser(User user) {
    if (_rejectedUid == user.uid) {
      return;
    }
    _rejectedUid = user.uid;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      setState(() {
        _rejectedDomainError = const DomainNotAllowedException().message;
      });
      await widget.authService.signOut();
    });
  }

  void _ensureProfileExists(User user) {
    if (_ensuringProfileUid == user.uid) {
      return;
    }
    _ensuringProfileUid = user.uid;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(
        widget.authService.userService
            .syncUserProfile(user)
            .then((_) {
              if (!mounted) return;
              if (_profileSyncFailed) {
                setState(() {
                  _profileSyncFailed = false;
                });
              }
            })
            .catchError((_) {
              if (!mounted) return;
              setState(() {
                _profileSyncFailed = true;
              });
            }),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: widget.authService.authStateChanges,
      builder: (context, authSnapshot) {
        if (authSnapshot.connectionState == ConnectionState.waiting) {
          return const _LoadingScaffold(message: 'Checking session...');
        }

        final User? firebaseUser = authSnapshot.data;
        if (firebaseUser == null) {
          _rejectedUid = null;
          _ensuringProfileUid = null;
          _profileSyncFailed = false;
          return SignInScreen(
            authService: widget.authService,
            initialError: _rejectedDomainError,
            onErrorCleared: () {
              if (_rejectedDomainError != null) {
                setState(() {
                  _rejectedDomainError = null;
                });
              }
            },
          );
        }

        // Block any session outside @students.au.edu.pk before loading Firestore.
        if (!AuthService.isAllowedDomain(firebaseUser.email)) {
          _rejectNonUniversityUser(firebaseUser);
          return const _LoadingScaffold(
            message: 'Verifying Air University domain...',
          );
        }

        return StreamBuilder<AppUser?>(
          stream: widget.authService.userService.watchUserProfile(
            firebaseUser.uid,
          ),
          builder: (context, profileSnapshot) {
            if (profileSnapshot.hasError || _profileSyncFailed) {
              return _ProfileErrorScaffold(
                authService: widget.authService,
                onRetry: () => setState(() {
                  _ensuringProfileUid = null;
                  _profileSyncFailed = false;
                }),
              );
            }

            if (profileSnapshot.connectionState == ConnectionState.waiting) {
              return const _LoadingScaffold(
                message: 'Loading your CampusFind profile...',
              );
            }

            final AppUser? profile = profileSnapshot.data;
            if (profile == null) {
              _ensureProfileExists(firebaseUser);
              return const _LoadingScaffold(
                message: 'Syncing your Air University profile...',
              );
            }

            return switch (profile.role) {
              UserRole.student || UserRole.faculty => StudentHomeScreen(
                user: profile,
                authService: widget.authService,
              ),
              UserRole.moderator || UserRole.admin => StaffDashboardScreen(
                user: profile,
                authService: widget.authService,
              ),
            };
          },
        );
      },
    );
  }
}

class _LoadingScaffold extends StatelessWidget {
  const _LoadingScaffold({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final tokens = CampusThemeTokens.of(context);
    final loadingArt = tokens.assets.effectiveLoadingAsset;

    return Scaffold(
      body: ThemedBackdrop(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (loadingArt != null)
                const CampusFindLogo(size: 72)
              else
                const CampusFindLogo(size: 52),
              const SizedBox(height: 18),
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text(
                message,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileErrorScaffold extends StatelessWidget {
  const _ProfileErrorScaffold({
    required this.authService,
    required this.onRetry,
  });

  final AuthService authService;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                Icons.cloud_off_rounded,
                size: 48,
                color: Theme.of(context).colorScheme.error,
              ),
              const SizedBox(height: 16),
              Text(
                'Unable to load your CampusFind profile.',
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                children: <Widget>[
                  FilledButton(
                    onPressed: onRetry,
                    child: const Text('Retry'),
                  ),
                  SignOutButton(authService: authService),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
