import 'package:dartz/dartz.dart';

import '../../../../core/constants/enums.dart';
import '../../../../core/error/error_mapper.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/utils/logger.dart';
import '../../domain/entities/attendance_history_item.dart';
import '../../domain/repositories/history_repository.dart';
import '../../domain/value_objects/history_range.dart';
import '../datasources/history_local_datasource.dart';
import '../datasources/history_remote_datasource.dart';
import '../models/attendance_history_model.dart';

class HistoryRepositoryImpl implements HistoryRepository {
  HistoryRepositoryImpl({required HistoryDataSource remote}) : _remote = remote;

  final HistoryDataSource _remote;

  @override
  Future<Either<Failure, (List<AttendanceHistoryItem>, bool hasMore)>>
  getHistory({
    required HistoryRange range,
    required String teacherId,
    required AttendanceStatus? statusFilter,
    required DateTime? dateSearch,
    required String? cursor,
    required int limit,
  }) async {
    try {
      final (start, end) = range.period;
      final int offset = cursor != null ? int.tryParse(cursor) ?? 0 : 0;

      final List<AttendanceHistoryModel> rows = await _remote.fetchHistory(
        teacherId: teacherId,
        rangeStart: start,
        rangeEnd: end,
        limit: limit + 1,
        offset: offset,
      );

      final bool hasMore = rows.length > limit;
      final List<AttendanceHistoryModel> items = hasMore
          ? rows.sublist(0, limit)
          : rows;

      final List<AttendanceHistoryModel> filtered = _applyFilters(
        items,
        statusFilter: statusFilter,
        dateSearch: dateSearch,
      );

      return Right<Failure, (List<AttendanceHistoryItem>, bool hasMore)>((
        filtered.map((m) => m.toEntity()).toList(),
        hasMore,
      ));
    } catch (e, st) {
      AppLogger.error('history.get', e, st);
      return Left<Failure, (List<AttendanceHistoryItem>, bool hasMore)>(
        ErrorMapper.toFailure(e, st),
      );
    }
  }

  @override
  Future<Either<Failure, AttendanceHistoryItem>> getAttendanceDetail({
    required String attendanceId,
  }) async {
    try {
      final AttendanceHistoryModel? model = await _remote.fetchAttendanceDetail(
        attendanceId: attendanceId,
      );
      if (model == null) {
        return Left<Failure, AttendanceHistoryItem>(
          const ServerFailure('Attendance record not found'),
        );
      }
      return Right<Failure, AttendanceHistoryItem>(model.toEntity());
    } catch (e, st) {
      AppLogger.error('history.detail', e, st);
      return Left<Failure, AttendanceHistoryItem>(ErrorMapper.toFailure(e, st));
    }
  }

  @override
  Future<Either<Failure, String>> getSignedPhotoUrl({
    required String photoPath,
  }) async {
    try {
      final String url = await _remote.getSignedPhotoUrl(bucketPath: photoPath);
      return Right<Failure, String>(url);
    } catch (e, st) {
      AppLogger.error('history.photo_url', e, st);
      return Left<Failure, String>(ErrorMapper.toFailure(e, st));
    }
  }

  List<AttendanceHistoryModel> _applyFilters(
    List<AttendanceHistoryModel> items, {
    required AttendanceStatus? statusFilter,
    required DateTime? dateSearch,
  }) {
    var result = items;

    if (statusFilter != null) {
      result = result.where((item) => item.status == statusFilter).toList();
    }

    if (dateSearch != null) {
      final searchDate = DateTime(
        dateSearch.year,
        dateSearch.month,
        dateSearch.day,
      );
      result = result
          .where(
            (item) =>
                DateTime(item.date.year, item.date.month, item.date.day) ==
                searchDate,
          )
          .toList();
    }

    return result;
  }
}
