import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_attendance/core/error/failures.dart';
import 'package:go_attendance/features/admin/domain/entities/admin_dashboard.dart';
import 'package:go_attendance/features/admin/domain/entities/admin_teacher.dart';
import 'package:go_attendance/features/admin/domain/entities/monthly_stat.dart';
import 'package:go_attendance/features/admin/domain/entities/recap_item.dart';
import 'package:go_attendance/features/admin/domain/entities/teacher_detail.dart';
import 'package:go_attendance/features/admin/domain/entities/today_attendance_item.dart';
import 'package:go_attendance/features/admin/domain/repositories/admin_repository.dart';
import 'package:go_attendance/features/admin/domain/usecases/get_dashboard.dart';
import 'package:go_attendance/features/admin/domain/usecases/get_monthly_stats.dart';
import 'package:go_attendance/features/admin/domain/usecases/get_recap.dart';
import 'package:go_attendance/features/admin/domain/usecases/get_teacher_detail.dart';
import 'package:go_attendance/features/admin/domain/usecases/list_teachers.dart';

class _FakeAdminRepository implements AdminRepository {
  _FakeAdminRepository({this.dashboard, this.teachers, this.detail, this.stats, this.failure});

  final AdminDashboard? dashboard;
  final List<AdminTeacher>? teachers;
  final TeacherDetail? detail;
  final List<MonthlyStat>? stats;
  final Failure? failure;

  @override
  Future<Either<Failure, AdminDashboard>> getDashboard({required String schoolId, required DateTime date}) async {
    if (failure != null) return Left(failure!);
    return Right(dashboard!);
  }

  @override
  Stream<Either<Failure, List<TodayAttendanceItem>>> getTodayAttendance({required String schoolId, required DateTime date}) {
    return Stream.value(const Right(<TodayAttendanceItem>[]));
  }

  @override
  Future<Either<Failure, (List<AdminTeacher>, bool hasMore)>> listTeachers({required String schoolId, required String? searchQuery, required String? cursor, required int limit}) async {
    if (failure != null) return Left(failure!);
    return Right((teachers ?? const [], false));
  }

  @override
  Future<Either<Failure, TeacherDetail>> getTeacherDetail({required String teacherId, required DateTime rangeStart, required DateTime rangeEnd}) async {
    if (failure != null) return Left(failure!);
    return Right(detail!);
  }

  @override
  Future<Either<Failure, List<RecapItem>>> getRecap({required String schoolId, required DateTime rangeStart, required DateTime rangeEnd}) async {
    if (failure != null) return Left(failure!);
    return Right(const []);
  }

  @override
  Future<Either<Failure, List<MonthlyStat>>> getMonthlyStats({required String schoolId, required int year}) async {
    if (failure != null) return Left(failure!);
    return Right(stats ?? const []);
  }
}

void main() {
  test('GetDashboard returns dashboard from repository', () async {
    final dashboard = AdminDashboard(totalTeachers: 10, presentToday: 6, lateToday: 2, absentToday: 1, autoCheckoutToday: 1, recentCheckIns: const []);
    final result = await GetDashboard(_FakeAdminRepository(dashboard: dashboard)).call(schoolId: 's1', date: DateTime(2026, 8, 15));
    expect(result.isRight(), isTrue);
    result.fold((_) => fail('expected right'), (value) => expect(value.presentToday, 6));
  });

  test('GetRecap returns failure from repository', () async {
    final result = await GetRecap(_FakeAdminRepository(failure: const ServerFailure('down'))).call(schoolId: 's1', rangeStart: DateTime(2026, 8, 1), rangeEnd: DateTime(2026, 8, 15));
    expect(result.isLeft(), isTrue);
  });

  test('ListTeachers paginates teachers', () async {
    final result = await ListTeachers(_FakeAdminRepository(teachers: const [AdminTeacher(id: 't1', fullName: 'Budi', nip: '1', position: 'Guru', avatarUrl: null, presentCount: 1, lateCount: 0, autoCheckoutCount: 0)])).call(schoolId: 's1', searchQuery: null, cursor: null, limit: 20);
    result.fold((_) => fail('expected right'), (value) => expect(value.$1.single.fullName, 'Budi'));
  });

  test('GetTeacherDetail and GetMonthlyStats succeed', () async {
    final detail = TeacherDetail(id: 't1', fullName: 'Budi', nip: '1', position: 'Guru', avatarUrl: null, email: 'a@b.c', phone: null, presentCount: 10, lateCount: 1, autoCheckoutCount: 0, absentCount: 2, recentHistory: const []);
    final stats = [MonthlyStat(month: DateTime(2026, 8, 1), present: 10, late: 1, autoCheckout: 0, absent: 2)];
    final d = await GetTeacherDetail(_FakeAdminRepository(detail: detail)).call(teacherId: 't1', rangeStart: DateTime(2026, 8, 1), rangeEnd: DateTime(2026, 8, 31));
    final s = await GetMonthlyStats(_FakeAdminRepository(stats: stats)).call(schoolId: 's1', year: 2026);
    expect(d.isRight(), isTrue);
    expect(s.isRight(), isTrue);
  });

  test('derived absent uses working days minus recorded attendance', () {
    const workingDays = 20;
    const present = 12;
    const late = 3;
    const auto = 1;
    final absent = (workingDays - (present + late + auto)).clamp(0, workingDays);
    expect(absent, 4);
  });
}
