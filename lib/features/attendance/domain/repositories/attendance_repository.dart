import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../entities/attendance.dart';
import '../entities/attendance_validation.dart';

abstract interface class AttendanceRepository {
  Future<Either<Failure, Attendance>> submitCheckIn({
    required double lat,
    required double lng,
    required int distance,
    required String photoUrl,
  });

  Future<Either<Failure, Attendance>> submitCheckOut({
    required String attendanceId,
    required double lat,
    required double lng,
    required String photoUrl,
  });

  Future<Either<Failure, AttendanceValidation>> validateAttempt({
    required double lat,
    required double lng,
    required int distanceM,
    required DateTime checkInAt,
    required String teacherId,
  });
}
