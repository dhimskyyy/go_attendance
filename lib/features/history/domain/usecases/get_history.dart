import 'package:dartz/dartz.dart';

import '../../../../core/constants/enums.dart';
import '../../../../core/error/failures.dart';
import '../entities/attendance_history_item.dart';
import '../repositories/history_repository.dart';
import '../value_objects/history_range.dart';

class GetHistory {
  const GetHistory(this._repository);
  final HistoryRepository _repository;

  Future<Either<Failure, (List<AttendanceHistoryItem>, bool hasMore)>> call({
    required HistoryRange range,
    required String teacherId,
    AttendanceStatus? statusFilter,
    DateTime? dateSearch,
    String? cursor,
    int limit = 20,
  }) async => _repository.getHistory(
    range: range,
    teacherId: teacherId,
    statusFilter: statusFilter,
    dateSearch: dateSearch,
    cursor: cursor,
    limit: limit,
  );
}

class GetAttendanceDetail {
  const GetAttendanceDetail(this._repository);
  final HistoryRepository _repository;

  Future<Either<Failure, AttendanceHistoryItem>> call({
    required String attendanceId,
  }) async => _repository.getAttendanceDetail(attendanceId: attendanceId);
}
