import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_attendance/core/config/env.dart';
import 'package:go_attendance/core/error/failures.dart';
import 'package:go_attendance/core/routing/routes.dart';
import 'package:go_attendance/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:go_attendance/features/auth/data/providers/auth_data_providers.dart';
import 'package:go_attendance/features/auth/presentation/screens/register_screen.dart';
import 'package:go_router/go_router.dart';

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
  List<SchoolOption> schools = const <SchoolOption>[],
  bool schoolsError = false,
  bool wrapWithRouter = false,
  GlobalKey<ScaffoldMessengerState>? messengerKey,
}) {
  Widget body = child;
  if (wrapWithRouter) {
    final GoRouter router = GoRouter(
      initialLocation: Routes.register,
      routes: <RouteBase>[
        GoRoute(
          path: Routes.register,
          name: 'register',
          builder: (_, __) => child,
        ),
        GoRoute(
          path: Routes.login,
          name: 'login',
          builder: (_, __) => const Scaffold(body: Text('Login screen')),
        ),
      ],
    );
    body = MaterialApp.router(
      routerConfig: router,
      scaffoldMessengerKey: messengerKey,
    );
  } else {
    body = MaterialApp(home: child, scaffoldMessengerKey: messengerKey);
  }
  return ProviderScope(
    overrides: <Override>[
      envProvider.overrideWithValue(testEnv),
      authRepositoryProvider.overrideWith((Ref ref) => repo),
      // Stub the remote datasource so schoolsProvider resolves without
      // hitting Supabase.
      authRemoteDataSourceProvider.overrideWith((Ref ref) {
        return _StubAuthRemote(schools: schools, schoolsError: schoolsError);
      }),
    ],
    child: body,
  );
}

/// Minimal stub of [AuthRemoteDataSource] — only fulfils `listSchools`,
/// the only call the register screen makes to the datasource.
class _StubAuthRemote implements AuthRemoteDataSource {
  _StubAuthRemote({required this.schools, this.schoolsError = false});

  final List<SchoolOption> schools;
  final bool schoolsError;

  @override
  Future<List<SchoolOption>> listSchools({String? query}) async {
    if (schoolsError) {
      throw Exception('boom');
    }
    return schools;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('RegisterScreen — 4 UI states (school dropdown + submission)', () {
    testWidgets('renders all form fields in the idle state', (
      WidgetTester tester,
    ) async {
      final FakeAuthRepository repo = FakeAuthRepository();
      await tester.pumpWidget(
        _wrap(
          const RegisterScreen(),
          repo,
          schools: const <SchoolOption>[
            SchoolOption(id: 's1', name: 'SDN 1'),
            SchoolOption(id: 's2', name: 'SMP 2'),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Create teacher account'), findsOneWidget);
      expect(find.byType(TextFormField), findsNWidgets(6));
      expect(find.text('Register'), findsOneWidget);
      expect(find.text('Login'), findsOneWidget);
    });

    testWidgets('shows empty state when school list is empty', (
      WidgetTester tester,
    ) async {
      final FakeAuthRepository repo = FakeAuthRepository();
      await tester.pumpWidget(_wrap(const RegisterScreen(), repo));
      await tester.pumpAndSettle();

      expect(
        find.text('No schools available. Contact your administrator.'),
        findsOneWidget,
      );
    });

    testWidgets('shows retry banner when school list fails', (
      WidgetTester tester,
    ) async {
      final FakeAuthRepository repo = FakeAuthRepository();
      await tester.pumpWidget(
        _wrap(const RegisterScreen(), repo, schoolsError: true),
      );
      await tester.pumpAndSettle();

      expect(find.text('Could not load schools.'), findsOneWidget);
      expect(find.byIcon(Icons.refresh), findsOneWidget);
    });

    testWidgets('surfaces snackbar when registration fails', (
      WidgetTester tester,
    ) async {
      final GlobalKey<ScaffoldMessengerState> messengerKey =
          GlobalKey<ScaffoldMessengerState>();
      final FakeAuthRepository repo = FakeAuthRepository()
        ..registerResult = const Left<Failure, Unit>(
          ValidationFailure(
            'This email is already registered.',
            ValidationReason.emailInUse,
          ),
        );
      await tester.pumpWidget(
        _wrap(
          const RegisterScreen(),
          repo,
          schools: const <SchoolOption>[SchoolOption(id: 's1', name: 'SDN 1')],
          messengerKey: messengerKey,
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).at(0), 'Sari');
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'sari@example.com',
      );
      await tester.enterText(find.byType(TextFormField).at(2), 'password123');
      await tester.enterText(find.byType(TextFormField).at(3), 'password123');
      await tester.enterText(find.byType(TextFormField).at(4), '123456');
      await tester.enterText(
        find.byType(TextFormField).at(5),
        '+6281234567890',
      );

      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('SDN 1').last);
      await tester.pumpAndSettle();

      // Drag the scrollable up so the Register button enters the viewport.
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -400),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilledButton, 'Register'));
      await tester.pump(); // start async
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(seconds: 4));

      expect(
        find.descendant(
          of: find.byKey(messengerKey),
          matching: find.text('This email is already registered.'),
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'successful registration forwards the full input to the repository',
      (WidgetTester tester) async {
        final GlobalKey<ScaffoldMessengerState> messengerKey =
            GlobalKey<ScaffoldMessengerState>();
        final FakeAuthRepository repo = FakeAuthRepository()
          ..registerResult = const Right<Failure, Unit>(unit);
        await tester.pumpWidget(
          _wrap(
            const RegisterScreen(),
            repo,
            schools: const <SchoolOption>[
              SchoolOption(id: 's1', name: 'SDN 1'),
            ],
            wrapWithRouter: true,
            messengerKey: messengerKey,
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextFormField).at(0), 'Sari');
        await tester.enterText(
          find.byType(TextFormField).at(1),
          'sari@example.com',
        );
        await tester.enterText(find.byType(TextFormField).at(2), 'password123');
        await tester.enterText(find.byType(TextFormField).at(3), 'password123');
        await tester.enterText(find.byType(TextFormField).at(4), '123456');
        await tester.enterText(
          find.byType(TextFormField).at(5),
          '+6281234567890',
        );

        await tester.tap(find.byType(DropdownButtonFormField<String>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('SDN 1').last);
        await tester.pumpAndSettle();

        await tester.drag(
          find.byType(SingleChildScrollView),
          const Offset(0, -400),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.widgetWithText(FilledButton, 'Register'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        // Verify the full input was forwarded to the repository.
        expect(repo.lastRegisterInput, isNotNull);
        expect(repo.lastRegisterInput?.fullName, 'Sari');
        expect(repo.lastRegisterInput?.email, 'sari@example.com');
        expect(repo.lastRegisterInput?.schoolId, 's1');
        expect(repo.lastRegisterInput?.nip, '123456');
        expect(repo.lastRegisterInput?.phone, '+6281234567890');
        expect(repo.lastRegisterInput?.password, 'password123');
      },
    );
  });
}
