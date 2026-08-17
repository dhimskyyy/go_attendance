import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../entities/teacher_detail.dart';
import '../repositories/admin_repository.dart';

class GetTeacherDetail {
  GetTeacherDetail(this._repository);

  final AdminRepository _repository;

  Future<Either<Failure, TeacherDetail>> call({
    required String teacherId,
    required DateTime rangeStart,
    required DateTime rangeEnd,
  }) async {
    return _repository.getTeacherDetail(
      teacherId: teacherId,
      rangeStart: rangeStart,
      rangeEnd: rangeEnd,
    );
  }
}
