import 'package:dartz/dartz.dart';

import '../../../../core/error/error_mapper.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/utils/logger.dart';
import '../../../../services/cache_service.dart';
import '../../domain/entities/attendance.dart';
import '../../domain/repositories/attendance_repository.dart';
import '../datasources/attendance_remote_datasource.dart';
import '../models/attendance_model.dart';

class AttendanceRepositoryImpl implements AttendanceRepository {
  AttendanceRepositoryImpl({
    required AttendanceDataSource remote,
    required CacheService cache,
  }) : _remote = remote,
       _cache = cache;

  final AttendanceDataSource _remote;
  final CacheService _cache;

  @override
  Future<Either<Failure, Attendance>> submitCheckIn({
    required double lat,
    required double lng,
    required int distance,
    required String photoUrl,
  }) async {
    try {
      final AttendanceModel model = await _remote.submitCheckIn(
        lat: lat,
        lng: lng,
        distance: distance,
        photoUrl: photoUrl,
      );

      // Write-through to Hive today_attendance cache
      await _writeToCache(model);

      return Right<Failure, Attendance>(model.toEntity());
    } catch (e, st) {
      AppLogger.error('attendance.check_in', e, st);
      return Left<Failure, Attendance>(ErrorMapper.toFailure(e, st));
    }
  }

  @override
  Future<Either<Failure, Attendance>> submitCheckOut({
    required String attendanceId,
    required double lat,
    required double lng,
    required String photoUrl,
  }) async {
    try {
      final AttendanceModel model = await _remote.submitCheckOut(
        attendanceId: attendanceId,
        lat: lat,
        lng: lng,
        photoUrl: photoUrl,
      );

      // Write-through to Hive today_attendance cache
      await _writeToCache(model);

      return Right<Failure, Attendance>(model.toEntity());
    } catch (e, st) {
      AppLogger.error('attendance.check_out', e, st);
      return Left<Failure, Attendance>(ErrorMapper.toFailure(e, st));
    }
  }

  Future<void> _writeToCache(AttendanceModel model) async {
    try {
      final String key = _cacheKey(model.teacherId, model.attendanceDate);
      final Map<String, dynamic> cacheJson = <String, dynamic>{
        'attendance_date':
            '${model.attendanceDate.year.toString().padLeft(4, '0')}-${model.attendanceDate.month.toString().padLeft(2, '0')}-${model.attendanceDate.day.toString().padLeft(2, '0')}',
        if (model.checkInAt != null)
          'check_in_at': model.checkInAt!.toIso8601String(),
        if (model.checkOutAt != null)
          'check_out_at': model.checkOutAt!.toIso8601String(),
        'status': model.status,
        'is_late': model.isLate,
        'processing_status': model.processingStatus,
        if (model.distanceM != null) 'distance_m': model.distanceM,
        if (model.workingDurationMin != null)
          'working_duration_min': model.workingDurationMin,
        'id': model.id,
      };
      await _cache.putJson('today_attendance', key, cacheJson);
    } catch (e, st) {
      AppLogger.error('attendance.cache_write', e, st);
    }
  }

  String _cacheKey(String teacherId, DateTime date) =>
      '${teacherId}_${date.year}-${date.month}-${date.day}';
}
