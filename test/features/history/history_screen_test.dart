import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_attendance/core/constants/enums.dart';
import 'package:go_attendance/core/error/failures.dart';
import 'package:go_attendance/core/theme/app_theme.dart';
import 'package:go_attendance/features/auth/domain/entities/profile.dart';
import 'package:go_attendance/features/auth/presentation/providers/auth_providers.dart';
import 'package:go_attendance/features/history/domain/entities/attendance_history_item.dart';
import 'package:go_attendance/features/history/domain/repositories/history_repository.dart';
import 'package:go_attendance/features/history/domain/value_objects/history_range.dart';
import 'package:go_attendance/features/history/data/providers/history_data_providers.dart';
import 'package:go_attendance/features/history/presentation/screens/history_screen.dart';

void main() {
  Widget buildApp({required HistoryRepository repository}) {
    return ProviderScope(
      overrides: [
        currentProfileSelectorProvider.overrideWithValue(
          const Profile(
            id: 'u1', schoolId: 's1', role: UserRole.teacher,
            fullName: 'Test User', email: 'test@test.com',
          ),
        ),
        historyRepositoryProvider.overrideWithValue(repository),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: const HistoryScreen(),
      ),
    );
  }

  testWidgets('renders loading state', (tester) async {
    final completer = Completer<Either<Failure, (List<AttendanceHistoryItem>, bool)>>();
    await tester.pumpWidget(buildApp(repository: _FakeHistoryRepository(completer: completer)));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsWidgets);
    expect(find.text('Riwayat Presensi'), findsOneWidget);
    completer.complete(const Right(([], false)));
  });

  testWidgets('renders empty state', (tester) async {
    await tester.pumpWidget(buildApp(repository: _FakeHistoryRepository(items: [])));
    await tester.pumpAndSettle();
    expect(find.text('Tidak ada riwayat presensi.'), findsOneWidget);
  });

  testWidgets('renders history list', (tester) async {
    await tester.pumpWidget(buildApp(repository: _FakeHistoryRepository(items: [
      AttendanceHistoryItem(
        id: 'h1',
        date: DateTime(2026, 8, 17),
        checkInAt: DateTime(2026, 8, 17, 7, 0),
        checkOutAt: DateTime(2026, 8, 17, 16, 30),
        status: AttendanceStatus.present,
        isLate: false,
        distanceM: 150,
        workingDurationMin: 570,
        checkInPhotoUrl: null,
        checkOutPhotoUrl: null,
        processingStatus: ProcessingStatus.valid,
      ),
    ])));
    await tester.pumpAndSettle();
    expect(find.text('17 Aug 2026'), findsOneWidget);
  });

  testWidgets('renders error state', (tester) async {
    await tester.pumpWidget(buildApp(repository: _FakeHistoryRepository(error: true)));
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('has tab bar with 4 tabs', (tester) async {
    await tester.pumpWidget(buildApp(repository: _FakeHistoryRepository(items: [])));
    await tester.pumpAndSettle();
    expect(find.text('Harian'), findsOneWidget);
    expect(find.text('Mingguan'), findsOneWidget);
    expect(find.text('Bulanan'), findsOneWidget);
    expect(find.text('Tahunan'), findsOneWidget);
  });
}

class _FakeHistoryRepository implements HistoryRepository {
  _FakeHistoryRepository({this.items, this.error = false, this.completer});
  final List<AttendanceHistoryItem>? items;
  final bool error;
  final Completer<Either<Failure, (List<AttendanceHistoryItem>, bool)>>? completer;

  @override
  Future<Either<Failure, (List<AttendanceHistoryItem>, bool)>> getHistory({
    required HistoryRange range,
    required String teacherId,
    required AttendanceStatus? statusFilter,
    required DateTime? dateSearch,
    required String? cursor,
    required int limit,
  }) async {
    if (completer != null) return completer!.future;
    if (error) return Left(ServerFailure('Network error'));
    return Right((items ?? [], false));
  }

  @override
  Future<Either<Failure, AttendanceHistoryItem>> getAttendanceDetail({
    required String attendanceId,
  }) async => throw UnimplementedError();

  @override
  Future<Either<Failure, String>> getSignedPhotoUrl({
    required String photoPath,
  }) async => throw UnimplementedError();
}
