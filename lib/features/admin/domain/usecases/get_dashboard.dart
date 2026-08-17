import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../entities/admin_dashboard.dart';
import '../repositories/admin_repository.dart';

class GetDashboard {
  GetDashboard(this._repository);

  final AdminRepository _repository;

  Future<Either<Failure, AdminDashboard>> call({
    required String schoolId,
    required DateTime date,
  }) async {
    return _repository.getDashboard(schoolId: schoolId, date: date);
  }
}
