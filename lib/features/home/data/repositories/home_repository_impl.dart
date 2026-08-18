import 'package:dartz/dartz.dart';

import '../../../../core/constants/enums.dart';
import '../../../../core/error/error_mapper.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/utils/logger.dart';
import '../../../../services/cache_service.dart';
import '../../domain/entities/school.dart';
import '../../domain/entities/today_attendance.dart';
import '../../domain/repositories/home_repository.dart';
import '../datasources/home_remote_datasource.dart';
import '../models/home_models.dart';

class HomeRepositoryImpl implements HomeRepository {
  HomeRepositoryImpl({
    required HomeDataSource remote,
    required CacheService cache,
  }) : _remote = remote,
       _cache = cache;

  final HomeDataSource _remote;
  final CacheService _cache;

  @override
  Future<Either<Failure, School>> fetchSchool(String schoolId) async {
    // 1. Try local cache
    try {
      final Map<String, dynamic>? localJson = _cache.getJson(
        _remote.todayBoxName,
        'school_$schoolId',
      );
      if (localJson != null) {
        final SchoolModel localModel = SchoolModel.fromJson(localJson);
        return Right<Failure, School>(localModel.toEntity());
      }
    } catch (e, st) {
      AppLogger.error('home.school_cache_read', e, st);
    }

    // 2. Fetch remote
    try {
      final SchoolModel model = await _remote.fetchSchool(schoolId);
      // 3. Write-through to cache
      try {
        _cache.putJson(
          _remote.todayBoxName,
          'school_$schoolId',
          model.toJson(),
        );
      } catch (e, st) {
        AppLogger.error('home.school_cache_write', e, st);
      }
      return Right<Failure, School>(model.toEntity());
    } catch (e, st) {
      AppLogger.error('home.school', e, st);
      return Left<Failure, School>(ErrorMapper.toFailure(e, st));
    }
  }

  @override
  Future<Either<Failure, TodayAttendance>> fetchTodayAttendance({
    required String teacherId,
    required DateTime date,
  }) async {
    try {
      final TodayAttendanceModel? model = await _remote.fetchTodayAttendance(
        teacherId: teacherId,
        date: date,
      );
      final TodayAttendance entity =
          model?.toEntity() ??
          TodayAttendance(
            attendanceDate: date,
            status: AttendanceStatus.present,
            processingStatus: ProcessingStatus.valid,
          );
      return Right<Failure, TodayAttendance>(entity);
    } catch (e, st) {
      AppLogger.error('home.attendance', e, st);
      return Left<Failure, TodayAttendance>(ErrorMapper.toFailure(e, st));
    }
  }

  @override
  Future<Either<Failure, TodayAttendance>> getTodayAttendanceCached({
    required String teacherId,
    required DateTime date,
  }) async {
    final String key = _remote.cacheKey(teacherId, date);
    final String box = _remote.todayBoxName;

    // 1. Try local cache
    try {
      final Map<String, dynamic>? localJson = _cache.getJson(box, key);
      if (localJson != null) {
        final TodayAttendanceModel localModel = TodayAttendanceModel.fromJson(
          localJson,
        );
        return Right<Failure, TodayAttendance>(localModel.toEntity());
      }
    } catch (e, st) {
      AppLogger.error('home.cache_read', e, st);
    }

    // 2. Fetch remote
    final Either<Failure, TodayAttendance> remoteResult =
        await fetchTodayAttendance(teacherId: teacherId, date: date);

    // 3. Write-through to cache on success
    return remoteResult.fold(
      (Failure f) => remoteResult, // Forward failure
      (TodayAttendance att) {
        try {
          final TodayAttendanceModel model = TodayAttendanceModel.fromEntity(
            att,
          );
          _cache.putJson(box, key, model.toJson());
        } catch (e, st) {
          AppLogger.error('home.cache_write', e, st);
        }
        return Right<Failure, TodayAttendance>(att);
      },
    );
  }

  @override
  Future<Either<Failure, MonthlySummary>> fetchMonthlySummary({
    required String teacherId,
    required DateTime month,
  }) async {
    final String cacheKey = 'monthly_${teacherId}_${month.year}_${month.month}';

    // 1. Try local cache
    try {
      final Map<String, dynamic>? localJson = _cache.getJson(
        _remote.todayBoxName,
        cacheKey,
      );
      if (localJson != null) {
        return Right<Failure, MonthlySummary>(MonthlySummary(
          month: month,
          present: localJson['present'] as int? ?? 0,
          late: localJson['late'] as int? ?? 0,
          checkedOut: localJson['checkedOut'] as int? ?? 0,
          autoCheckout: localJson['autoCheckout'] as int? ?? 0,
        ));
      }
    } catch (e, st) {
      AppLogger.error('home.monthly_cache_read', e, st);
    }

    // 2. Fetch remote
    try {
      final List<TodayAttendanceModel> rows = await _remote
          .fetchMonthlyAttendance(teacherId: teacherId, month: month);

      int present = 0;
      int late = 0;
      int checkedOut = 0;
      int autoCheckout = 0;

      for (final TodayAttendanceModel row in rows) {
        if (row.processingStatus == ProcessingStatus.failedLocation) {
          continue;
        }

        switch (row.status) {
          case AttendanceStatus.present:
          case AttendanceStatus.late:
            if (row.isLate) {
              late++;
            } else {
              present++;
            }
            break;
          case AttendanceStatus.checkedOut:
            if (row.isLate) {
              late++;
            } else {
              present++;
            }
            checkedOut++;
            break;
          case AttendanceStatus.autoCheckout:
            if (row.isLate) {
              late++;
            } else {
              present++;
            }
            autoCheckout++;
            break;
        }
      }

      final MonthlySummary summary = MonthlySummary(
        month: month,
        present: present,
        late: late,
        checkedOut: checkedOut,
        autoCheckout: autoCheckout,
      );

      // 3. Write-through to cache
      try {
        _cache.putJson(_remote.todayBoxName, cacheKey, {
          'present': present,
          'late': late,
          'checkedOut': checkedOut,
          'autoCheckout': autoCheckout,
        });
      } catch (e, st) {
        AppLogger.error('home.monthly_cache_write', e, st);
      }

      return Right<Failure, MonthlySummary>(summary);
    } catch (e, st) {
      AppLogger.error('home.monthly_summary', e, st);
      return Left<Failure, MonthlySummary>(ErrorMapper.toFailure(e, st));
    }
  }
}
