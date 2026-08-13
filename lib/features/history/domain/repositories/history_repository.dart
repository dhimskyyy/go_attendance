import 'package:dartz/dartz.dart';
import 'package:flutter/foundation.dart';

import '../../../../core/constants/enums.dart';
import '../../../../core/error/failures.dart';
import '../entities/attendance_history_item.dart';
import '../value_objects/history_range.dart';

abstract interface class HistoryRepository {
  Future<Either<Failure, (List<AttendanceHistoryItem>, bool hasMore)>>
  getHistory({
    required HistoryRange range,
    required String teacherId,
    required AttendanceStatus? statusFilter,
    required DateTime? dateSearch,
    required String? cursor,
    required int limit,
  });

  Future<Either<Failure, AttendanceHistoryItem>> getAttendanceDetail({
    required String attendanceId,
  });

  Future<Either<Failure, String>> getSignedPhotoUrl({
    required String photoPath,
  });
}

@immutable
class HistoryQuery {
  const HistoryQuery({
    required this.range,
    this.statusFilter,
    this.dateSearch,
    this.cursor,
    this.limit = 20,
  });

  final HistoryRange range;
  final AttendanceStatus? statusFilter;
  final DateTime? dateSearch;
  final String? cursor;
  final int limit;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HistoryQuery &&
          runtimeType == other.runtimeType &&
          range == other.range &&
          statusFilter == other.statusFilter &&
          cursor == other.cursor &&
          limit == other.limit;

  @override
  int get hashCode =>
      range.hashCode ^ statusFilter.hashCode ^ cursor.hashCode ^ limit.hashCode;
}
