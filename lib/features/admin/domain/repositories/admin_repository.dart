import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../entities/admin_dashboard.dart';
import '../entities/admin_teacher.dart';
import '../entities/monthly_stat.dart';
import '../entities/recap_item.dart';
import '../entities/teacher_detail.dart';
import '../entities/today_attendance_item.dart';

abstract interface class AdminRepository {
  Future<Either<Failure, AdminDashboard>> getDashboard({
    required String schoolId,
    required DateTime date,
  });

  Stream<Either<Failure, List<TodayAttendanceItem>>> getTodayAttendance({
    required String schoolId,
    required DateTime date,
  });

  Future<Either<Failure, (List<AdminTeacher>, bool hasMore)>> listTeachers({
    required String schoolId,
    required String? searchQuery,
    required String? cursor,
    required int limit,
  });

  Future<Either<Failure, TeacherDetail>> getTeacherDetail({
    required String teacherId,
    required DateTime rangeStart,
    required DateTime rangeEnd,
  });

  Future<Either<Failure, List<RecapItem>>> getRecap({
    required String schoolId,
    required DateTime rangeStart,
    required DateTime rangeEnd,
  });

  Future<Either<Failure, List<MonthlyStat>>> getMonthlyStats({
    required String schoolId,
    required int year,
  });

  Future<Either<Failure, int>> broadcastAnnouncement({
    required String title,
    required String body,
  });

  Future<Either<Failure, String>> getSignedPhotoUrl({
    required String photoPath,
  });
}
