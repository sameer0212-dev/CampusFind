import 'package:campusfind/models/app_user.dart';
import 'package:campusfind/screens/sign_in_screen.dart';
import 'package:campusfind/screens/staff_dashboard_screen.dart';
import 'package:campusfind/screens/student_home_screen.dart';
import 'package:campusfind/services/auth_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Domain enforcement', () {
    test('accepts @students.au.edu.pk with trimming and case normalization', () {
      expect(
        AuthService.isAllowedDomain('  231001@STUDENTS.AU.EDU.PK  '),
        isTrue,
      );
      expect(
        AuthService.isAllowedDomain('student@students.au.edu.pk'),
        isTrue,
      );
    });

    test('rejects non-university, bare domain, and lookalike emails', () {
      expect(AuthService.isAllowedDomain('user@gmail.com'), isFalse);
      expect(AuthService.isAllowedDomain('user@au.edu.pk'), isFalse);
      expect(AuthService.isAllowedDomain('user@evilstudents.au.edu.pk'), isFalse);
      expect(AuthService.isAllowedDomain('@students.au.edu.pk'), isFalse);
      expect(AuthService.isAllowedDomain(''), isFalse);
      expect(AuthService.isAllowedDomain(null), isFalse);
    });
  });

  group('UserRole parsing', () {
    test('parses student, moderator, and admin roles safely', () {
      expect(UserRole.fromString('student'), UserRole.student);
      expect(UserRole.fromString('Moderator'), UserRole.moderator);
      expect(UserRole.fromString('ADMIN'), UserRole.admin);
      expect(UserRole.fromString('unknown'), UserRole.student);
      expect(UserRole.fromString(null), UserRole.student);
    });
  });

  group('Module 1 screens', () {
    testWidgets('SignInScreen renders branding, domain notice, and error', (
      WidgetTester tester,
    ) async {
      final authService = AuthService();

      await tester.pumpWidget(
        MaterialApp(
          home: SignInScreen(
            authService: authService,
            initialError: const DomainNotAllowedException().message,
          ),
        ),
      );

      expect(find.text('CampusFind'), findsOneWidget);
      expect(find.text('Continue with Google'), findsOneWidget);
      expect(
        find.textContaining('@students.au.edu.pk'),
        findsAtLeastNWidgets(1),
      );
    });

    testWidgets('SignInScreen dismisses error banner cleanly', (
      WidgetTester tester,
    ) async {
      final authService = AuthService();

      await tester.pumpWidget(
        MaterialApp(
          home: SignInScreen(
            authService: authService,
            initialError: const DomainNotAllowedException().message,
          ),
        ),
      );

      expect(find.byTooltip('Dismiss error'), findsOneWidget);
      await tester.tap(find.byTooltip('Dismiss error'));
      await tester.pump();

      expect(find.byTooltip('Dismiss error'), findsNothing);
    });

    testWidgets('StudentHomeScreen shows student role and Sign Out', (
      WidgetTester tester,
    ) async {
      final authService = AuthService();
      const student = AppUser(
        uid: 'u1',
        email: '231001@students.au.edu.pk',
        displayName: 'Ayesha Khan',
        photoUrl: null,
        role: UserRole.student,
        campus: AppUser.defaultCampus,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: StudentHomeScreen(
            user: student,
            authService: authService,
          ),
        ),
      );

      expect(find.text('Ayesha Khan'), findsOneWidget);
      expect(find.text('Student'), findsAtLeastNWidgets(1));
      expect(find.text('Sign Out'), findsOneWidget);
    });

    testWidgets('StaffDashboardScreen distinguishes moderator and admin', (
      WidgetTester tester,
    ) async {
      final authService = AuthService();
      const admin = AppUser(
        uid: 'u2',
        email: 'admin@students.au.edu.pk',
        displayName: 'Bilal Ahmed',
        photoUrl: null,
        role: UserRole.admin,
        campus: AppUser.defaultCampus,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: StaffDashboardScreen(
            user: admin,
            authService: authService,
          ),
        ),
      );

      expect(find.text('CampusFind Admin'), findsOneWidget);
      expect(find.text('Administrator Privileges Active'), findsOneWidget);
      expect(find.text('Sign Out'), findsOneWidget);
    });
  });
}
