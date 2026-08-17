import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../entities/recap_item.dart';
import '../repositories/admin_repository.dart';

class GetRecap {
  GetRecap(this._repository);

  final AdminRepository _repository;

  Future<Either<Failure, List<RecapItem>>> call({
    required String schoolId,
    required DateTime rangeStart,
    required DateTime rangeEnd,
  }) async {
    return _repository.getRecap(
      schoolId: schoolId,
      rangeStart: rangeStart,
      rangeEnd: rangeEnd,
    );
  }
}
