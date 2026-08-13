import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../entities/attendance.dart';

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
}
