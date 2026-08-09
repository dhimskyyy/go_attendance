import 'package:dartz/dartz.dart';
import 'package:flutter/foundation.dart';

import '../../../../core/error/failures.dart';
import '../entities/school.dart';
import '../entities/today_attendance.dart';

abstract interface class HomeRepository {
  Future<Either<Failure, School>> fetchSchool(String schoolId);
  Future<Either<Failure, TodayAttendance>> fetchTodayAttendance({
    required String teacherId,
    required DateTime date,
  });

  /// Cache-first read: returns cached TodayAttendance immediately if present,
  /// otherwise fetches from remote. The remote result is also written back to
  /// cache for the next cold start.
  Future<Either<Failure, TodayAttendance>> getTodayAttendanceCached({
    required String teacherId,
    required DateTime date,
  });

  /// Fetches a roll-up of this teacher's attendance for the current month.
  Future<Either<Failure, MonthlySummary>> fetchMonthlySummary({
    required String teacherId,
    required DateTime month,
  });
}

@immutable
class MonthlySummary {
  const MonthlySummary({
    required this.month,
    required this.present,
    required this.late,
    required this.checkedOut,
    required this.autoCheckout,
  });

  final DateTime month;
  final int present;
  final int late;
  final int checkedOut;
  final int autoCheckout;

  int get total => present + late + checkedOut + autoCheckout;
}
