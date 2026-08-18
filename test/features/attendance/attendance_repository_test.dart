import 'package:flutter_test/flutter_test.dart';
import 'package:go_attendance/core/error/failures.dart';
import 'package:go_attendance/features/attendance/data/datasources/attendance_remote_datasource.dart';
import 'package:go_attendance/features/attendance/data/models/attendance_model.dart';
import 'package:go_attendance/features/attendance/data/repositories/attendance_repository_impl.dart';
import 'package:go_attendance/services/cache_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _FakeCache implements CacheService {
  final Map<String, Map<String, dynamic>> store =
      <String, Map<String, dynamic>>{};

  @override
  Future<void> putJson(
    String box,
    String key,
    Map<String, dynamic> value,
  ) async {
    store['$box/$key'] = value;
  }

  @override
  Map<String, dynamic>? getJson(String box, String key) => store['$box/$key'];

  @override
  Future<void> remove(String box, String key) async =>
      store.remove('$box/$key');

  @override
  Future<void> clear(String box) async => store.clear();
}

class _MockDataSource implements AttendanceDataSource {
  Object? errorToThrow;
  AttendanceModel? returnModel;

  @override
  Future<AttendanceModel> submitCheckIn({
    required double lat,
    required double lng,
    required int distance,
    required String photoUrl,
  }) async {
    if (errorToThrow != null) throw errorToThrow!;
    return returnModel!;
  }

  @override
  Future<AttendanceModel> submitCheckOut({
    required String attendanceId,
    required double lat,
    required double lng,
    required String photoUrl,
  }) async {
    if (errorToThrow != null) throw errorToThrow!;
    return returnModel!;
  }

  @override
  Future<Map<String, dynamic>> validateAttendance({
    required double lat,
    required double lng,
    required int distanceM,
    required DateTime checkInAt,
    required String teacherId,
  }) async {
    if (errorToThrow != null) throw errorToThrow!;
    return <String, dynamic>{
      'valid': true,
      'status': 'present',
      'is_late': false,
      'distance_m': 100,
      'school_time': '07:00',
      'timezone': 'Asia/Jakarta',
    };
  }
}

void main() {
  group('AttendanceRepositoryImpl Error Mapping', () {
    late _MockDataSource remote;
    late _FakeCache cache;
    late AttendanceRepositoryImpl repo;

    setUp(() {
      remote = _MockDataSource();
      cache = _FakeCache();
      repo = AttendanceRepositoryImpl(remote: remote, cache: cache);
    });

    test('maps Postgres DUPLICATE to ValidationFailure', () async {
      remote.errorToThrow = const PostgrestException(
        message: 'DUPLICATE',
        code: 'P0001',
      );

      final result = await repo.submitCheckIn(
        lat: 0.0,
        lng: 0.0,
        distance: 10,
        photoUrl: 'url',
      );

      expect(result.isLeft(), isTrue);
      result.fold((failure) {
        expect(failure, isA<ValidationFailure>());
        expect(
          (failure as ValidationFailure).reason,
          ValidationReason.duplicate,
        );
      }, (_) => fail('expected Left'));
    });

    test('maps Postgres TOO_EARLY to ValidationFailure', () async {
      remote.errorToThrow = const PostgrestException(
        message: 'TOO_EARLY',
        code: 'P0001',
      );

      final result = await repo.submitCheckIn(
        lat: 0.0,
        lng: 0.0,
        distance: 10,
        photoUrl: 'url',
      );

      expect(result.isLeft(), isTrue);
      result.fold((failure) {
        expect(failure, isA<ValidationFailure>());
        expect(
          (failure as ValidationFailure).reason,
          ValidationReason.tooEarly,
        );
      }, (_) => fail('expected Left'));
    });

    test('maps Postgres HOLIDAY to ValidationFailure', () async {
      remote.errorToThrow = const PostgrestException(
        message: 'HOLIDAY',
        code: 'P0001',
      );

      final result = await repo.submitCheckIn(
        lat: 0.0,
        lng: 0.0,
        distance: 10,
        photoUrl: 'url',
      );

      expect(result.isLeft(), isTrue);
      result.fold((failure) {
        expect(failure, isA<ValidationFailure>());
        expect((failure as ValidationFailure).reason, ValidationReason.holiday);
      }, (_) => fail('expected Left'));
    });

    test(
      'maps Postgres CHECKOUT_TOO_EARLY to localized ValidationFailure',
      () async {
        remote.errorToThrow = const PostgrestException(
          message: 'CHECKOUT_TOO_EARLY',
          code: 'P0001',
        );

        final result = await repo.submitCheckOut(
          attendanceId: 'att-1',
          lat: 0.0,
          lng: 0.0,
          photoUrl: 'url',
        );

        expect(result.isLeft(), isTrue);
        result.fold((failure) {
          expect(failure, isA<ValidationFailure>());
          expect(
            failure.message,
            'Presensi pulang baru dapat dilakukan mulai pukul 16:00.',
          );
          expect(
            (failure as ValidationFailure).reason,
            ValidationReason.tooLate,
          );
        }, (_) => fail('expected Left'));
      },
    );

    test('maps Postgres NO_CHECKIN to localized ValidationFailure', () async {
      remote.errorToThrow = const PostgrestException(
        message: 'NO_CHECKIN',
        code: 'P0001',
      );

      final result = await repo.submitCheckOut(
        attendanceId: 'att-1',
        lat: 0.0,
        lng: 0.0,
        photoUrl: 'url',
      );

      expect(result.isLeft(), isTrue);
      result.fold((failure) {
        expect(failure, isA<ValidationFailure>());
        expect(
          failure.message,
          'Anda belum melakukan presensi masuk hari ini.',
        );
        expect(
          (failure as ValidationFailure).reason,
          ValidationReason.noCheckIn,
        );
      }, (_) => fail('expected Left'));
    });

    test('validateAttempt maps valid result to AttendanceValidation', () async {
      final result = await repo.validateAttempt(
        lat: -6.2,
        lng: 106.8,
        distanceM: 120,
        checkInAt: DateTime.utc(2026, 8, 18, 0, 0),
        teacherId: 't1',
      );

      expect(result.isRight(), isTrue);
      result.fold(
        (_) => fail('expected Right'),
        (validation) {
          expect(validation.valid, isTrue);
          expect(validation.status, 'present');
          expect(validation.isLate, isFalse);
          expect(validation.distanceM, 100);
          expect(validation.schoolTime, '07:00');
          expect(validation.timezone, 'Asia/Jakarta');
        },
      );
    });

    test('validateAttempt maps FunctionsHttpException to failure', () async {
      remote.errorToThrow = const FunctionsHttpException(status: 403);
      final result = await repo.validateAttempt(
        lat: -6.2,
        lng: 106.8,
        distanceM: 120,
        checkInAt: DateTime.utc(2026, 8, 18, 0, 0),
        teacherId: 't1',
      );

      expect(result.isLeft(), isTrue);
    });
  });
}
