import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../entities/monthly_stat.dart';
import '../repositories/admin_repository.dart';

class GetMonthlyStats {
  GetMonthlyStats(this._repository);

  final AdminRepository _repository;

  Future<Either<Failure, List<MonthlyStat>>> call({
    required String schoolId,
    required int year,
  }) async {
    return _repository.getMonthlyStats(schoolId: schoolId, year: year);
  }
}
