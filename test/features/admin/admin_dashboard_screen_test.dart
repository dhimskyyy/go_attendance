import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_attendance/core/error/failures.dart';
import 'package:go_attendance/core/theme/app_theme.dart';
import 'package:go_attendance/features/admin/domain/entities/admin_dashboard.dart';
import 'package:go_attendance/features/admin/domain/usecases/get_dashboard.dart';
import 'package:go_attendance/features/admin/presentation/providers/admin_providers.dart';
import 'package:go_attendance/features/admin/presentation/screens/admin_dashboard_screen.dart';
import 'package:go_attendance/features/admin/presentation/widgets/admin_loading.dart';
import 'package:go_attendance/features/auth/domain/entities/profile.dart';
import 'package:go_attendance/features/auth/presentation/providers/auth_providers.dart';
import 'package:go_attendance/core/constants/enums.dart';

void main() {
  testWidgets('renders loading skeleton', (tester) async {
    final completer = Completer<Either<Failure, AdminDashboard>>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentProfileSelectorProvider.overrideWithValue(
            const Profile(
              id: 'u1', schoolId: 's1', role: UserRole.admin,
              fullName: 'Admin', email: 'admin@test.com',
            ),
          ),
          getDashboardProvider.overrideWithValue(
            _FakeGetDashboard(completer),
          ),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const AdminDashboardScreen()),
      ),
    );
    expect(find.byType(AdminLoading), findsOneWidget);
    completer.complete(Right(AdminDashboard(
      totalTeachers: 0, presentToday: 0, lateToday: 0,
      absentToday: 0, autoCheckoutToday: 0, recentCheckIns: [],
    )));
  });

  testWidgets('renders error state with retry button', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentProfileSelectorProvider.overrideWithValue(
            const Profile(
              id: 'u1', schoolId: 's1', role: UserRole.admin,
              fullName: 'Admin', email: 'admin@test.com',
            ),
          ),
          getDashboardProvider.overrideWithValue(
            _FakeGetDashboard.error('Network error'),
          ),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const AdminDashboardScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
  });

  testWidgets('renders admin dashboard screen with app bar', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentProfileSelectorProvider.overrideWithValue(
            const Profile(
              id: 'u1', schoolId: 's1', role: UserRole.admin,
              fullName: 'Admin', email: 'admin@test.com',
            ),
          ),
          getDashboardProvider.overrideWithValue(
            _FakeGetDashboard.success(AdminDashboard(
              totalTeachers: 10,
              presentToday: 7,
              lateToday: 2,
              absentToday: 1,
              autoCheckoutToday: 0,
              recentCheckIns: [],
            )),
          ),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const AdminDashboardScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Dashboard Admin'), findsOneWidget);
    expect(find.text('Ringkasan hari ini'), findsOneWidget);
  });
}

class _FakeGetDashboard implements GetDashboard {
  _FakeGetDashboard(this._completer)
      : _resultValue = null;
  _FakeGetDashboard.error(String msg)
      : _completer = null,
        _resultValue = Left(ServerFailure(msg));
  _FakeGetDashboard.success(AdminDashboard data)
      : _completer = null,
        _resultValue = Right(data);

  final Completer<Either<Failure, AdminDashboard>>? _completer;
  final Either<Failure, AdminDashboard>? _resultValue;

  @override
  Future<Either<Failure, AdminDashboard>> call({
    required String schoolId,
    required DateTime date,
  }) async {
    if (_completer != null) return _completer.future;
    return _resultValue!;
  }
}
