import 'package:dartz/dartz.dart';

import '../../../../core/constants/enums.dart';
import '../../../../core/error/error_mapper.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/utils/logger.dart';
import '../../../history/domain/entities/attendance_history_item.dart';
import '../../domain/entities/admin_dashboard.dart';
import '../../domain/entities/admin_teacher.dart';
import '../../domain/entities/monthly_stat.dart';
import '../../domain/entities/recap_item.dart';
import '../../domain/entities/teacher_detail.dart';
import '../../domain/entities/today_attendance_item.dart';
import '../../domain/repositories/admin_repository.dart';
import '../datasources/admin_data_source.dart';
import '../models/today_attendance_model.dart';

class AdminRepositoryImpl implements AdminRepository {
  AdminRepositoryImpl({required AdminDataSource remote})
    : _remote = remote;

  final AdminDataSource _remote;

  @override
  Future<Either<Failure, AdminDashboard>> getDashboard({
    required String schoolId,
    required DateTime date,
  }) async {
    try {
      final model = await _remote.fetchDashboard(
        schoolId: schoolId,
        date: date,
      );
      return Right<Failure, AdminDashboard>(model.toEntity());
    } catch (e, st) {
      AppLogger.error('admin.dashboard', e, st);
      return Left<Failure, AdminDashboard>(ErrorMapper.toFailure(e, st));
    }
  }

  @override
  Stream<Either<Failure, List<TodayAttendanceItem>>> getTodayAttendance({
    required String schoolId,
    required DateTime date,
  }) {
    return _remote
        .streamTodayAttendance(schoolId: schoolId, date: date)
        .map(
          (List<TodayAttendanceModel> rows) =>
              Right<Failure, List<TodayAttendanceItem>>(
                rows.map((m) => m.toEntity()).toList(),
              ),
        )
        .handleError((Object e, StackTrace st) {
          AppLogger.error('admin.today', e, st);
          return Left<Failure, List<TodayAttendanceItem>>(
            ErrorMapper.toFailure(e, st),
          );
        });
  }

  @override
  Future<Either<Failure, (List<AdminTeacher>, bool hasMore)>> listTeachers({
    required String schoolId,
    required String? searchQuery,
    required String? cursor,
    required int limit,
  }) async {
    try {
      final (rows, hasMore) = await _remote.listTeachers(
        schoolId: schoolId,
        searchQuery: searchQuery,
        cursor: cursor,
        limit: limit,
      );
      return Right<Failure, (List<AdminTeacher>, bool hasMore)>(
        (rows.map((m) => m.toEntity()).toList(), hasMore),
      );
    } catch (e, st) {
      AppLogger.error('admin.teachers', e, st);
      return Left<Failure, (List<AdminTeacher>, bool hasMore)>(
        ErrorMapper.toFailure(e, st),
      );
    }
  }

  @override
  Future<Either<Failure, TeacherDetail>> getTeacherDetail({
    required String teacherId,
    required DateTime rangeStart,
    required DateTime rangeEnd,
  }) async {
    try {
      final dynamic raw = await _remote.getTeacherDetail(
        teacherId: teacherId,
        rangeStart: rangeStart,
        rangeEnd: rangeEnd,
      );

      final List<dynamic> records = (raw['records'] as List?) ?? [];
      final Map<String, dynamic>? profile =
          raw['profile'] as Map<String, dynamic>?;

      int present = 0;
      int late = 0;
      int auto = 0;
      final List<AttendanceHistoryItem> history = [];

      for (final dynamic r in records) {
        final Map<String, dynamic> row = r as Map<String, dynamic>;
        final String status = (row['status'] as String?) ?? 'present';
        final bool isLate = (row['is_late'] as bool?) ?? false;
        if (status == 'present') present += 1;
        if (status == 'late' || (isLate && status == 'present')) late += 1;
        if (status == 'auto_checkout') auto += 1;

        history.add(
          AttendanceHistoryItem(
            id: row['id'] as String,
            date: DateTime.parse(row['attendance_date'] as String),
            checkInAt: row['check_in_at'] == null
                ? null
                : DateTime.parse(row['check_in_at'] as String),
            checkOutAt: row['check_out_at'] == null
                ? null
                : DateTime.parse(row['check_out_at'] as String),
            status: AttendanceStatus.fromWire(status),
            isLate: isLate,
            distanceM: row['distance_m'] as int?,
            workingDurationMin: row['working_duration_min'] as int?,
            checkInPhotoUrl: row['check_in_photo_url'] as String?,
            checkOutPhotoUrl: row['check_out_photo_url'] as String?,
            processingStatus: ProcessingStatus.fromWire(
              (row['processing_status'] as String?) ?? 'valid',
            ),
          ),
        );
      }

      final int days = rangeEnd.difference(rangeStart).inDays + 1;
      final int recorded = present + late + auto;
      final int absent = (days - recorded).clamp(0, days);

      return Right<Failure, TeacherDetail>(
        TeacherDetail(
          id: teacherId,
          fullName: profile?['full_name'] as String? ?? 'Unknown',
          nip: profile?['nip'] as String?,
          position: profile?['position'] as String?,
          avatarUrl: profile?['avatar_url'] as String?,
          email: profile?['email'] as String? ?? '',
          phone: profile?['phone'] as String?,
          presentCount: present,
          lateCount: late,
          autoCheckoutCount: auto,
          absentCount: absent,
          recentHistory: history.take(20).toList(),
        ),
      );
    } catch (e, st) {
      AppLogger.error('admin.teacher_detail', e, st);
      return Left<Failure, TeacherDetail>(ErrorMapper.toFailure(e, st));
    }
  }

  @override
  Future<Either<Failure, List<RecapItem>>> getRecap({
    required String schoolId,
    required DateTime rangeStart,
    required DateTime rangeEnd,
  }) async {
    try {
      final List<dynamic> rows = await _remote.fetchRecap(
        schoolId: schoolId,
        rangeStart: rangeStart,
        rangeEnd: rangeEnd,
      );
      return Right<Failure, List<RecapItem>>(
        rows
            .cast<dynamic>()
            .map((m) => (m as dynamic).toEntity() as RecapItem)
            .toList(),
      );
    } catch (e, st) {
      AppLogger.error('admin.recap', e, st);
      return Left<Failure, List<RecapItem>>(ErrorMapper.toFailure(e, st));
    }
  }

  @override
  Future<Either<Failure, List<MonthlyStat>>> getMonthlyStats({
    required String schoolId,
    required int year,
  }) async {
    try {
      final List<dynamic> rows = await _remote.fetchMonthlyStats(
        schoolId: schoolId,
        year: year,
      );
      return Right<Failure, List<MonthlyStat>>(
        rows
            .cast<dynamic>()
            .map((m) => (m as dynamic).toEntity() as MonthlyStat)
            .toList(),
      );
    } catch (e, st) {
      AppLogger.error('admin.monthly', e, st);
      return Left<Failure, List<MonthlyStat>>(ErrorMapper.toFailure(e, st));
    }
  }

  @override
  Future<Either<Failure, int>> broadcastAnnouncement({
    required String title,
    required String body,
  }) async {
    try {
      final int sent = await _remote.broadcastAnnouncement(
        title: title,
        body: body,
      );
      return Right<Failure, int>(sent);
    } catch (e, st) {
      AppLogger.error('admin.broadcast', e, st);
      return Left<Failure, int>(ErrorMapper.toFailure(e, st));
    }
  }

  @override
  Future<Either<Failure, String>> getSignedPhotoUrl({
    required String photoPath,
  }) async {
    try {
      final String url = await _remote.getSignedPhotoUrl(photoPath: photoPath);
      return Right<Failure, String>(url);
    } catch (e, st) {
      AppLogger.error('admin.photo_url', e, st);
      return Left<Failure, String>(ErrorMapper.toFailure(e, st));
    }
  }
}
