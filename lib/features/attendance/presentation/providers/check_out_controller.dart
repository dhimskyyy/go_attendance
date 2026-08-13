import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/error_mapper.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/utils/logger.dart';
import '../../../../services/storage_service.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../home/domain/value_objects/geo_point.dart';
import '../../../home/presentation/providers/home_providers.dart';
import '../../data/providers/attendance_data_providers.dart';
import '../../domain/entities/attendance.dart';
import '../../domain/usecases/submit_check_out.dart';

class CheckOutController extends AutoDisposeAsyncNotifier<Attendance?> {
  @override
  FutureOr<Attendance?> build() => null;

  Future<void> submit({
    required String attendanceId,
    required double lat,
    required double lng,
    required Uint8List photoBytes,
  }) async {
    state = const AsyncValue<Attendance?>.loading();
    AppLogger.info('check_out', 'submit() called');

    final profile = ref.read(currentProfileSelectorProvider);
    if (profile == null) {
      state = AsyncValue<Attendance?>.error(
        const ValidationFailure(
          'No active profile.',
          ValidationReason.noCheckIn,
        ),
        StackTrace.current,
      );
      return;
    }

    final DateTime now = DateTime.now();

    try {
      AppLogger.info('check_out', 'Uploading check-out photo to storage...');
      final StorageService storage = ref.read(storageServiceProvider);
      final String photoUrl = await storage.uploadAttendancePhoto(
        teacherId: profile.id,
        attendanceDate: now,
        kind: 'checkout',
        bytes: photoBytes,
      );
      AppLogger.info('check_out', 'Photo uploaded: $photoUrl');

      AppLogger.info('check_out', 'Calling rpc_submit_check_out...');
      final SubmitCheckOut useCase = ref.read(submitCheckOutUseCaseProvider);
      final result = await useCase(
        CheckOutInput(
          attendanceId: attendanceId,
          point: GeoPoint(lat: lat, lng: lng),
          photoUrl: photoUrl,
        ),
      );

      result.fold(
        (failure) {
          AppLogger.warn('check_out', 'UseCase returned failure: $failure');
          state = AsyncValue<Attendance?>.error(failure, StackTrace.current);
        },
        (attendance) {
          AppLogger.info('check_out', 'UseCase returned success');
          state = AsyncValue<Attendance?>.data(attendance);
          ref.invalidate(todayAttendanceProvider);
          ref.invalidate(monthlySummaryProvider);
        },
      );
    } catch (e, st) {
      AppLogger.error('check_out', e, st);
      state = AsyncValue<Attendance?>.error(ErrorMapper.toFailure(e, st), st);
    }
  }
}

final AutoDisposeAsyncNotifierProvider<CheckOutController, Attendance?>
checkOutControllerProvider =
    AsyncNotifierProvider.autoDispose<CheckOutController, Attendance?>(
      CheckOutController.new,
    );
