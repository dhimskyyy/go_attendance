import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../../../home/domain/value_objects/geo_point.dart';
import '../entities/attendance.dart';
import '../repositories/attendance_repository.dart';

class CheckOutInput {
  const CheckOutInput({
    required this.attendanceId,
    required this.point,
    required this.photoUrl,
  });

  final String attendanceId;
  final GeoPoint point;
  final String photoUrl;
}

class SubmitCheckOut {
  const SubmitCheckOut(this._repo);
  final AttendanceRepository _repo;

  Future<Either<Failure, Attendance>> call(CheckOutInput input) =>
      _repo.submitCheckOut(
        attendanceId: input.attendanceId,
        lat: input.point.lat,
        lng: input.point.lng,
        photoUrl: input.photoUrl,
      );
}
