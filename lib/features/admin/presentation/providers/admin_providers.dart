import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/failures.dart';
import '../../../../services/supabase_service.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/datasources/admin_data_source.dart';
import '../../data/datasources/admin_remote_datasource.dart';
import '../../data/repositories/admin_repository_impl.dart';
import '../../domain/entities/admin_dashboard.dart';
import '../../domain/entities/admin_teacher.dart';
import '../../domain/entities/monthly_stat.dart';
import '../../domain/entities/recap_item.dart';
import '../../domain/entities/teacher_detail.dart';
import '../../domain/entities/today_attendance_item.dart';
import '../../domain/repositories/admin_repository.dart';
import '../../domain/usecases/broadcast_announcement.dart';
import '../../domain/usecases/get_admin_signed_photo_url.dart';
import '../../domain/usecases/get_dashboard.dart';
import '../../domain/usecases/get_monthly_stats.dart';
import '../../domain/usecases/get_recap.dart';
import '../../domain/usecases/get_teacher_detail.dart';
import '../../domain/usecases/get_today_attendance.dart';
import '../../domain/usecases/list_teachers.dart';

final adminDataSourceProvider = Provider<AdminDataSource>((ref) {
  return AdminRemoteDataSource(supabase: ref.watch(supabaseServiceProvider));
});

final adminRepositoryProvider = Provider<AdminRepository>((ref) {
  return AdminRepositoryImpl(remote: ref.watch(adminDataSourceProvider));
});

final getDashboardProvider = Provider<GetDashboard>((ref) {
  return GetDashboard(ref.watch(adminRepositoryProvider));
});

final getTodayAttendanceProvider = Provider<GetTodayAttendance>((ref) {
  return GetTodayAttendance(ref.watch(adminRepositoryProvider));
});

final listTeachersUseCaseProvider = Provider<ListTeachers>((ref) {
  return ListTeachers(ref.watch(adminRepositoryProvider));
});

final getTeacherDetailProvider = Provider<GetTeacherDetail>((ref) {
  return GetTeacherDetail(ref.watch(adminRepositoryProvider));
});

final getRecapProvider = Provider<GetRecap>((ref) {
  return GetRecap(ref.watch(adminRepositoryProvider));
});

final getMonthlyStatsProvider = Provider<GetMonthlyStats>((ref) {
  return GetMonthlyStats(ref.watch(adminRepositoryProvider));
});

final broadcastAnnouncementProvider = Provider<BroadcastAnnouncement>((ref) {
  return BroadcastAnnouncement(ref.watch(adminRepositoryProvider));
});

final getAdminSignedPhotoUrlProvider = Provider<GetAdminSignedPhotoUrl>((ref) {
  return GetAdminSignedPhotoUrl(ref.watch(adminRepositoryProvider));
});

final adminDashboardProvider = FutureProvider<AdminDashboard>((ref) async {
  final profile = ref.watch(currentProfileSelectorProvider);
  if (profile == null) throw const AuthFailure('Admin session not found');
  final result = await ref
      .watch(getDashboardProvider)
      .call(schoolId: profile.schoolId, date: DateTime.now());
  return result.fold((failure) => throw failure, (data) => data);
});

final todayAttendanceAdminProvider =
    StreamProvider<List<TodayAttendanceItem>>((ref) {
      final profile = ref.watch(currentProfileSelectorProvider);
      if (profile == null) {
        return Stream<List<TodayAttendanceItem>>.error(
          const AuthFailure('Admin session not found'),
        );
      }
      return ref
          .watch(getTodayAttendanceProvider)
          .call(schoolId: profile.schoolId, date: DateTime.now())
          .map((result) => result.fold((failure) => throw failure, (data) => data));
    });

class TeacherListQuery {
  const TeacherListQuery({this.searchQuery, this.cursor, this.limit = 20});

  final String? searchQuery;
  final String? cursor;
  final int limit;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TeacherListQuery &&
          searchQuery == other.searchQuery &&
          cursor == other.cursor &&
          limit == other.limit;

  @override
  int get hashCode => Object.hash(searchQuery, cursor, limit);
}

final teacherListProvider = FutureProvider.family<
    (List<AdminTeacher>, bool hasMore),
    TeacherListQuery>((ref, query) async {
  final profile = ref.watch(currentProfileSelectorProvider);
  if (profile == null) throw const AuthFailure('Admin session not found');
  final result = await ref.watch(listTeachersUseCaseProvider).call(
        schoolId: profile.schoolId,
        searchQuery: query.searchQuery,
        cursor: query.cursor,
        limit: query.limit,
      );
  return result.fold((failure) => throw failure, (data) => data);
});

final teacherDetailProvider = FutureProvider.family<TeacherDetail, String>((
  ref,
  id,
) async {
  final now = DateTime.now();
  final start = DateTime(now.year, now.month, 1);
  final end = DateTime(now.year, now.month + 1, 0);
  final result = await ref.watch(getTeacherDetailProvider).call(
        teacherId: id,
        rangeStart: start,
        rangeEnd: end,
      );
  return result.fold((failure) => throw failure, (data) => data);
});

class RecapRange {
  const RecapRange({required this.start, required this.end});

  final DateTime start;
  final DateTime end;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RecapRange && start == other.start && end == other.end;

  @override
  int get hashCode => Object.hash(start, end);
}

final recapProvider = FutureProvider.family<List<RecapItem>, RecapRange>((
  ref,
  range,
) async {
  final profile = ref.watch(currentProfileSelectorProvider);
  if (profile == null) throw const AuthFailure('Admin session not found');
  final result = await ref.watch(getRecapProvider).call(
        schoolId: profile.schoolId,
        rangeStart: range.start,
        rangeEnd: range.end,
      );
  return result.fold((failure) => throw failure, (data) => data);
});

final monthlyStatsProvider = FutureProvider.family<List<MonthlyStat>, int>((
  ref,
  year,
) async {
  final profile = ref.watch(currentProfileSelectorProvider);
  if (profile == null) throw const AuthFailure('Admin session not found');
  final result = await ref.watch(getMonthlyStatsProvider).call(
        schoolId: profile.schoolId,
        year: year,
      );
  return result.fold((failure) => throw failure, (data) => data);
});

/// Resolves a private attendance photo into a signed URL through the
/// `sign-photo-url` Edge Function, which enforces same-school admin access.
final adminSignedPhotoUrlProvider = FutureProvider.autoDispose
    .family<String, String>((ref, photoPath) async {
  final result = await ref
      .watch(getAdminSignedPhotoUrlProvider)
      .call(photoPath: photoPath);
  return result.fold((failure) => throw failure, (url) => url);
});

class BroadcastState {
  const BroadcastState({required this.inProgress, this.sent});

  final bool inProgress;
  final int? sent;
}

class BroadcastNotifier extends Notifier<BroadcastState> {
  @override
  BroadcastState build() => const BroadcastState(inProgress: false);

  Future<Failure?> send({required String title, required String body}) async {
    state = const BroadcastState(inProgress: true);
    final result = await ref
        .read(broadcastAnnouncementProvider)
        .call(title: title, body: body);
    return result.fold(
      (failure) {
        state = const BroadcastState(inProgress: false);
        return failure;
      },
      (sent) {
        state = BroadcastState(inProgress: false, sent: sent);
        return null;
      },
    );
  }
}

final broadcastAnnouncementNotifierProvider =
    NotifierProvider<BroadcastNotifier, BroadcastState>(BroadcastNotifier.new);
