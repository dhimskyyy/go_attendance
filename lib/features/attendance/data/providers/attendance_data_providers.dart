import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../services/cache_service.dart';
import '../../../../services/supabase_service.dart';
import '../../domain/repositories/attendance_repository.dart';
import '../../domain/usecases/submit_check_in.dart';
import '../../domain/usecases/submit_check_out.dart';
import '../../domain/usecases/validate_attendance.dart';
import '../datasources/attendance_remote_datasource.dart';
import '../repositories/attendance_repository_impl.dart';

final Provider<AttendanceDataSource> attendanceRemoteDataSourceProvider =
    Provider<AttendanceDataSource>(
      (Ref ref) => AttendanceRemoteDataSource(
        supabase: ref.watch(supabaseServiceProvider),
      ),
    );

final Provider<AttendanceRepository> attendanceRepositoryProvider =
    Provider<AttendanceRepository>(
      (Ref ref) => AttendanceRepositoryImpl(
        remote: ref.watch(attendanceRemoteDataSourceProvider),
        cache: ref.watch(cacheServiceProvider),
      ),
    );

final Provider<SubmitCheckIn> submitCheckInUseCaseProvider =
    Provider<SubmitCheckIn>(
      (Ref ref) => SubmitCheckIn(ref.watch(attendanceRepositoryProvider)),
    );

final Provider<SubmitCheckOut> submitCheckOutUseCaseProvider =
    Provider<SubmitCheckOut>(
      (Ref ref) => SubmitCheckOut(ref.watch(attendanceRepositoryProvider)),
    );

final Provider<ValidateAttendance> validateAttendanceUseCaseProvider =
    Provider<ValidateAttendance>(
      (Ref ref) => ValidateAttendance(ref.watch(attendanceRepositoryProvider)),
    );
