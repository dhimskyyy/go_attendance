import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_attendance/core/constants/enums.dart';
import 'package:go_attendance/core/error/failures.dart';
import 'package:go_attendance/features/auth/domain/entities/profile.dart';
import 'package:go_attendance/features/auth/presentation/providers/auth_providers.dart';
import 'package:go_attendance/features/admin/domain/entities/admin_dashboard.dart';
import 'package:go_attendance/features/admin/domain/entities/admin_teacher.dart';
import 'package:go_attendance/features/admin/domain/entities/monthly_stat.dart';
import 'package:go_attendance/features/admin/domain/entities/recap_item.dart';
import 'package:go_attendance/features/admin/domain/entities/teacher_detail.dart';
import 'package:go_attendance/features/admin/domain/entities/today_attendance_item.dart';
import 'package:go_attendance/features/admin/domain/repositories/admin_repository.dart';
import 'package:go_attendance/features/admin/presentation/providers/admin_providers.dart';
import 'package:go_attendance/features/history/domain/entities/attendance_history_item.dart';
import 'package:go_attendance/features/history/domain/repositories/history_repository.dart';
import 'package:go_attendance/features/history/domain/value_objects/history_range.dart';
import 'package:go_attendance/features/history/data/providers/history_data_providers.dart';
import 'package:go_attendance/features/history/presentation/widgets/attendance_detail_widgets.dart';

void main() {
  Widget buildApp({
    required HistoryRepository repository,
    Profile? profile,
    AdminRepository? adminRepository,
  }) {
    return ProviderScope(
      overrides: [
        if (profile != null)
          currentProfileSelectorProvider.overrideWithValue(profile),
        if (adminRepository != null)
          adminRepositoryProvider.overrideWithValue(adminRepository),
        historyRepositoryProvider.overrideWithValue(repository),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: PhotoViewer(photoPath: 'u1/2026-08-18/checkin.jpg'),
        ),
      ),
    );
  }

  testWidgets('renders loading state while signing photo url',
      (tester) async {
    final completer = Completer<Either<Failure, String>>();
    await tester.pumpWidget(
      buildApp(repository: _FakeHistoryRepository(urlCompleter: completer)),
    );
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    completer.complete(const Right('https://signed.example/photo.jpg'));
  });

  testWidgets('renders network image with resolved signed url',
      (tester) async {
    await tester.pumpWidget(
      buildApp(repository: _FakeHistoryRepository(signedUrl: 'https://signed.example/photo.jpg')),
    );
    await tester.pump();
    await tester.pump();

    final image = tester.widget<Image>(find.byType(Image));
    final networkImage = image.image as NetworkImage;
    expect(networkImage.url, 'https://signed.example/photo.jpg');
  });

  testWidgets('renders error state when signing fails', (tester) async {
    await tester.pumpWidget(
      buildApp(repository: _FakeHistoryRepository(urlError: true)),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('Foto tidak dapat dimuat.'), findsOneWidget);
  });

  testWidgets('admin uses edge function signed photo url', (tester) async {
    const profile = Profile(
      id: 'a1', schoolId: 's1', role: UserRole.admin,
      fullName: 'Admin', email: 'admin@test.com',
    );
    await tester.pumpWidget(
      buildApp(
        repository: _FakeHistoryRepository(signedUrl: 'https://history.example/photo.jpg'),
        profile: profile,
        adminRepository: _FakeAdminRepository(
          signedUrl: 'https://edge.example/photo.jpg',
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    final image = tester.widget<Image>(find.byType(Image));
    final networkImage = image.image as NetworkImage;
    expect(networkImage.url, 'https://edge.example/photo.jpg');
  });
}

class _FakeAdminRepository implements AdminRepository {
  _FakeAdminRepository({this.signedUrl});

  final String? signedUrl;

  @override
  Future<Either<Failure, String>> getSignedPhotoUrl({
    required String photoPath,
  }) async => Right(signedUrl ?? 'https://edge.example/photo.jpg');

  @override
  Future<Either<Failure, int>> broadcastAnnouncement({
    required String title,
    required String body,
  }) async => throw UnimplementedError();

  @override
  Future<Either<Failure, AdminDashboard>> getDashboard({
    required String schoolId,
    required DateTime date,
  }) async => throw UnimplementedError();

  @override
  Stream<Either<Failure, List<TodayAttendanceItem>>> getTodayAttendance({
    required String schoolId,
    required DateTime date,
  }) => throw UnimplementedError();

  @override
  Future<Either<Failure, (List<AdminTeacher>, bool hasMore)>> listTeachers({
    required String schoolId,
    required String? searchQuery,
    required String? cursor,
    required int limit,
  }) async => throw UnimplementedError();

  @override
  Future<Either<Failure, TeacherDetail>> getTeacherDetail({
    required String teacherId,
    required DateTime rangeStart,
    required DateTime rangeEnd,
  }) async => throw UnimplementedError();

  @override
  Future<Either<Failure, List<RecapItem>>> getRecap({
    required String schoolId,
    required DateTime rangeStart,
    required DateTime rangeEnd,
  }) async => throw UnimplementedError();

  @override
  Future<Either<Failure, List<MonthlyStat>>> getMonthlyStats({
    required String schoolId,
    required int year,
  }) async => throw UnimplementedError();
}

class _FakeHistoryRepository implements HistoryRepository {
  _FakeHistoryRepository({
    this.signedUrl,
    this.urlError = false,
    this.urlCompleter,
  });

  final String? signedUrl;
  final bool urlError;
  final Completer<Either<Failure, String>>? urlCompleter;

  @override
  Future<Either<Failure, (List<AttendanceHistoryItem>, bool)>> getHistory({
    required HistoryRange range,
    required String teacherId,
    required AttendanceStatus? statusFilter,
    required DateTime? dateSearch,
    required String? cursor,
    required int limit,
  }) async => throw UnimplementedError();

  @override
  Future<Either<Failure, AttendanceHistoryItem>> getAttendanceDetail({
    required String attendanceId,
  }) async => throw UnimplementedError();

  @override
  Future<Either<Failure, String>> getSignedPhotoUrl({
    required String photoPath,
  }) async {
    if (urlCompleter != null) return urlCompleter!.future;
    if (urlError) return const Left(ServerFailure('Sign failed'));
    return Right(signedUrl ?? 'https://signed.example/photo.jpg');
  }
}