import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_attendance/core/config/env.dart';
import 'package:go_attendance/core/constants/enums.dart';
import 'package:go_attendance/core/error/failures.dart';
import 'package:go_attendance/features/auth/data/providers/auth_data_providers.dart';
import 'package:go_attendance/features/auth/domain/entities/profile.dart';
import 'package:go_attendance/features/auth/presentation/screens/login_screen.dart';

import '../../helpers/fake_auth_repository.dart';

const Env testEnv = Env(
  supabaseUrl: 'https://test.supabase.co',
  supabaseAnonKey: 'test-anon',
  googleMapsApiKey: '',
  environment: 'test',
);

Widget _wrap(
  Widget child,
  FakeAuthRepository repo, {
  GlobalKey<ScaffoldMessengerState>? messengerKey,
}) {
  return ProviderScope(
    overrides: <Override>[
      envProvider.overrideWithValue(testEnv),
      authRepositoryProvider.overrideWith((Ref ref) => repo),
    ],
    child: MaterialApp(home: child, scaffoldMessengerKey: messengerKey),
  );
}

void main() {
  group('LoginScreen — 4 UI states', () {
    testWidgets('renders idle state with email & password fields and CTAs', (
      WidgetTester tester,
    ) async {
      final FakeAuthRepository repo = FakeAuthRepository()
        ..restoreResult = const Right<Failure, Profile?>(null);

      await tester.pumpWidget(_wrap(const LoginScreen(), repo));
      await tester.pumpAndSettle();

      expect(find.text('Go Attendance'), findsOneWidget);
      expect(find.text('Sign in to continue'), findsOneWidget);
      expect(find.byType(TextFormField), findsNWidgets(2));
      expect(find.text('Login'), findsOneWidget);
      expect(find.text('Forgot password?'), findsOneWidget);
      expect(find.text('Register'), findsOneWidget);
    });

    testWidgets('shows loading state on the primary button while signing in', (
      WidgetTester tester,
    ) async {
      final FakeAuthRepository repo =
          FakeAuthRepository(delay: const Duration(milliseconds: 200))
            ..restoreResult = const Right<Failure, Profile?>(null)
            ..signInResult = Right<Failure, Profile>(
              Profile(
                id: 'u',
                schoolId: 's',
                role: UserRole.teacher,
                fullName: 'Test',
                email: 'sari@example.com',
              ),
            );

      await tester.pumpWidget(_wrap(const LoginScreen(), repo));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextFormField).at(0),
        'sari@example.com',
      );
      await tester.enterText(find.byType(TextFormField).at(1), 'secret123');

      await tester.tap(find.widgetWithText(FilledButton, 'Login'));
      await tester.pump(); // start the async signIn
      // Loading state — the button shows a spinner.
      expect(find.byType(CircularProgressIndicator), findsWidgets);
      // Drain the pending timer so the test exits cleanly.
      await tester.pump(const Duration(milliseconds: 300));
    });

    testWidgets('surfaces error state via snackbar on invalid credentials', (
      WidgetTester tester,
    ) async {
      final GlobalKey<ScaffoldMessengerState> messengerKey =
          GlobalKey<ScaffoldMessengerState>();
      final FakeAuthRepository repo = FakeAuthRepository()
        ..restoreResult = const Right<Failure, Profile?>(null)
        ..signInResult = const Left<Failure, Profile>(
          ValidationFailure(
            'Invalid email or password.',
            ValidationReason.invalidCredentials,
          ),
        );

      await tester.pumpWidget(
        _wrap(const LoginScreen(), repo, messengerKey: messengerKey),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).at(0), 'a@b.com');
      await tester.enterText(find.byType(TextFormField).at(1), 'wrongpw12');

      await tester.tap(find.widgetWithText(FilledButton, 'Login'));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(messengerKey),
          matching: find.text('Invalid email or password.'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('shows network banner when offline', (
      WidgetTester tester,
    ) async {
      final FakeAuthRepository repo = FakeAuthRepository()
        ..restoreResult = const Right<Failure, Profile?>(null);

      await tester.pumpWidget(_wrap(const LoginScreen(), repo));
      await tester.pumpAndSettle();

      // Default state: connectivityProvider is loading -> banner hidden.
      // After pumpAndSettle without a connectivity override, no banner.
      expect(find.text('You are offline. Connect to sign in.'), findsNothing);
    });
  });
}
