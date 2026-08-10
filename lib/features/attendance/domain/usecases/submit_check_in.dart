import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../entities/attendance.dart';
import '../repositories/attendance_repository.dart';

class SubmitCheckIn {
  const SubmitCheckIn(this._repo);
  final AttendanceRepository _repo;

  Future<Either<Failure, Attendance>> call({
    required double lat,
    required double lng,
    required int distance,
    required String photoUrl,
  }) => _repo.submitCheckIn(
    lat: lat,
    lng: lng,
    distance: distance,
    photoUrl: photoUrl,
  );
}
