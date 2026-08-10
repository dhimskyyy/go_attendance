import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/error_mapper.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/utils/logger.dart';
import '../../../../services/storage_service.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../home/presentation/providers/home_providers.dart';
import '../../data/providers/attendance_data_providers.dart';
import '../../domain/entities/attendance.dart';
import '../../domain/usecases/submit_check_in.dart';

class CheckInController extends AutoDisposeAsyncNotifier<Attendance?> {
  @override
  FutureOr<Attendance?> build() => null;

  Future<void> submit({
    required double lat,
    required double lng,
    required int distance,
    required Uint8List photoBytes,
  }) async {
    state = const AsyncValue<Attendance?>.loading();
    AppLogger.info('check_in', 'submit() called');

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

    // 1. Upload photo to private storage bucket
    state = const AsyncValue<Attendance?>.loading();
    final DateTime now = DateTime.now();

    try {
      AppLogger.info('check_in', 'Uploading photo to storage...');
      final StorageService storage = ref.read(storageServiceProvider);
      final String photoUrl = await storage.uploadAttendancePhoto(
        teacherId: profile.id,
        attendanceDate: now,
        kind: 'checkin',
        bytes: photoBytes,
      );
      AppLogger.info('check_in', 'Photo uploaded: $photoUrl');

      // 2. Submit check-in to database via RPC
      AppLogger.info('check_in', 'Calling rpc_submit_check_in...');
      final SubmitCheckIn useCase = ref.read(submitCheckInUseCaseProvider);
      final result = await useCase(
        lat: lat,
        lng: lng,
        distance: distance,
        photoUrl: photoUrl,
      );

      result.fold(
        (failure) {
          AppLogger.warn('check_in', 'UseCase returned failure: $failure');
          state = AsyncValue<Attendance?>.error(failure, StackTrace.current);
        },
        (attendance) {
          AppLogger.info('check_in', 'UseCase returned success');
          state = AsyncValue<Attendance?>.data(attendance);
          // Invalidate home screen today status provider to trigger reload
          ref.invalidate(todayAttendanceProvider);
          ref.invalidate(monthlySummaryProvider);
        },
      );
    } catch (e, st) {
      AppLogger.error('check_in', e, st);
      state = AsyncValue<Attendance?>.error(ErrorMapper.toFailure(e, st), st);
    }
  }
}

final AutoDisposeAsyncNotifierProvider<CheckInController, Attendance?>
checkInControllerProvider =
    AsyncNotifierProvider.autoDispose<CheckInController, Attendance?>(
      CheckInController.new,
    );
