import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_attendance/core/error/failures.dart';
import 'package:go_attendance/core/theme/app_theme.dart';
import 'package:go_attendance/features/admin/domain/entities/admin_dashboard.dart';
import 'package:go_attendance/features/admin/domain/usecases/broadcast_announcement.dart';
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
    expect(find.byIcon(Icons.campaign_outlined), findsOneWidget);
  });

  testWidgets('opens broadcast dialog and sends announcement', (tester) async {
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
              totalTeachers: 0, presentToday: 0, lateToday: 0,
              absentToday: 0, autoCheckoutToday: 0, recentCheckIns: [],
            )),
          ),
          broadcastAnnouncementProvider.overrideWithValue(
            _FakeBroadcastAnnouncement(),
          ),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const AdminDashboardScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.campaign_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Kirim Pengumuman'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Rapat Guru');
    await tester.enterText(find.byType(TextField).last, 'Dihadiri semua');
    await tester.tap(find.text('Kirim'));
    await tester.pumpAndSettle();

    expect(find.text('Pengumuman berhasil dikirim'), findsOneWidget);
  });

  testWidgets('shows failure snackbar when broadcast fails', (tester) async {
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
              totalTeachers: 0, presentToday: 0, lateToday: 0,
              absentToday: 0, autoCheckoutToday: 0, recentCheckIns: [],
            )),
          ),
          broadcastAnnouncementProvider.overrideWithValue(
            _FakeBroadcastAnnouncement.error(),
          ),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const AdminDashboardScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.campaign_outlined));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Rapat Guru');
    await tester.tap(find.text('Kirim'));
    await tester.pumpAndSettle();

    expect(find.text('Gagal mengirim pengumuman.'), findsOneWidget);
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

class _FakeBroadcastAnnouncement implements BroadcastAnnouncement {
  _FakeBroadcastAnnouncement({this.failure});

  final Failure? failure;

  @override
  Future<Either<Failure, int>> call({
    required String title,
    required String body,
  }) async {
    if (failure != null) return Left(failure!);
    return const Right(5);
  }

  factory _FakeBroadcastAnnouncement.error() =>
      _FakeBroadcastAnnouncement(
        failure: const ServerFailure('Gagal mengirim pengumuman.'),
      );
}
