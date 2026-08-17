import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../entities/today_attendance_item.dart';
import '../repositories/admin_repository.dart';

class GetTodayAttendance {
  GetTodayAttendance(this._repository);

  final AdminRepository _repository;

  Stream<Either<Failure, List<TodayAttendanceItem>>> call({
    required String schoolId,
    required DateTime date,
  }) {
    return _repository.getTodayAttendance(schoolId: schoolId, date: date);
  }
}
