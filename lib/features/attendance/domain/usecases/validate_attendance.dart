import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../entities/attendance_validation.dart';
import '../repositories/attendance_repository.dart';

/// Server-side re-validation of a potential attendance attempt via the
/// `validate-attendance` Edge Function (TDD §8.8). Optional — the authoritative
/// derivation still happens in `rpc_submit_check_in` / `rpc_submit_check_out`.
class ValidateAttendance {
  ValidateAttendance(this._repository);

  final AttendanceRepository _repository;

  Future<Either<Failure, AttendanceValidation>> call({
    required double lat,
    required double lng,
    required int distanceM,
    required DateTime checkInAt,
    required String teacherId,
  }) {
    return _repository.validateAttempt(
      lat: lat,
      lng: lng,
      distanceM: distanceM,
      checkInAt: checkInAt,
      teacherId: teacherId,
    );
  }
}