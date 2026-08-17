import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../entities/admin_teacher.dart';
import '../repositories/admin_repository.dart';

class ListTeachers {
  ListTeachers(this._repository);

  final AdminRepository _repository;

  Future<Either<Failure, (List<AdminTeacher>, bool hasMore)>> call({
    required String schoolId,
    required String? searchQuery,
    required String? cursor,
    required int limit,
  }) async {
    return _repository.listTeachers(
      schoolId: schoolId,
      searchQuery: searchQuery,
      cursor: cursor,
      limit: limit,
    );
  }
}
