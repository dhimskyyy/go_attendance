import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_attendance/core/constants/enums.dart';
import 'package:go_attendance/core/error/failures.dart';
import 'package:go_attendance/features/home/data/datasources/home_remote_datasource.dart';
import 'package:go_attendance/features/home/data/models/home_models.dart';
import 'package:go_attendance/features/home/data/repositories/home_repository_impl.dart';
import 'package:go_attendance/services/cache_service.dart';

class _FakeCache implements CacheService {
  final Map<String, Map<String, dynamic>> _store =
      <String, Map<String, dynamic>>{};
  bool writeShouldFail = false;

  @override
  Future<void> putJson(
    String box,
    String key,
    Map<String, dynamic> value,
  ) async {
    if (writeShouldFail) throw Exception('write fail');
    _store.putIfAbsent('$box/$key', () => value);
    _store['$box/$key'] = value;
  }

  @override
  Map<String, dynamic>? getJson(String box, String key) => _store['$box/$key'];

  @override
  Future<void> remove(String box, String key) async {
    _store.remove('$box/$key');
  }

  @override
  Future<void> clear(String box) async {
    _store.removeWhere((k, _) => k.startsWith('$box/'));
  }
}

class _FakeDataSource implements HomeDataSource {
  int remoteCalls = 0;
  TodayAttendanceModel? remoteReturn;
  List<TodayAttendanceModel> monthlyReturn = <TodayAttendanceModel>[];
  bool throwNetwork = false;

  @override
  Future<SchoolModel> fetchSchool(String schoolId) async =>
      SchoolModel.fromJson(<String, dynamic>{
        'id': schoolId,
        'name': 'Test School',
        'latitude': 0.0,
        'longitude': 0.0,
        'allowed_radius_m': 100,
        'timezone': 'Asia/Jakarta',
        'checkin_start': '06:00',
        'ontime_threshold': '07:15',
        'checkout_start': '16:00',
      });

  @override
  Future<TodayAttendanceModel?> fetchTodayAttendance({
    required String teacherId,
    required DateTime date,
  }) async {
    remoteCalls++;
    if (throwNetwork) {
      throw SocketExceptionForTest();
    }
    return remoteReturn;
  }

  @override
  Future<List<TodayAttendanceModel>> fetchMonthlyAttendance({
    required String teacherId,
    required DateTime month,
  }) async => monthlyReturn;

  @override
  Future<bool> isOnline() async => true;

  @override
  String cacheKey(String teacherId, DateTime date) =>
      '${teacherId}_${date.year}-${date.month}-${date.day}';

  @override
  String get todayBoxName => 'today_attendance';
}

class SocketExceptionForTest implements Exception {}

void main() {
  group('HomeRepositoryImpl cache-first read', () {
    test('returns cached value without hitting remote', () async {
      final _FakeDataSource remote = _FakeDataSource();
      final _FakeCache cache = _FakeCache();
      final HomeRepositoryImpl repo = HomeRepositoryImpl(
        remote: remote,
        cache: cache,
      );

      final DateTime today = DateTime.now();
      await cache.putJson(
        'today_attendance',
        remote.cacheKey('teacher-1', today),
        <String, dynamic>{
          'attendance_date': today.toIso8601String().substring(0, 10),
          'status': 'present',
          'processing_status': 'valid',
        },
      );

      final result = await repo.getTodayAttendanceCached(
        teacherId: 'teacher-1',
        date: today,
      );

      expect(result.isRight(), isTrue);
      expect(remote.remoteCalls, 0);
    });

    test('fetches from remote on cache miss and writes through', () async {
      final _FakeDataSource remote = _FakeDataSource()
        ..remoteReturn = TodayAttendanceModel(
          attendanceDate: DateTime.now(),
          status: AttendanceStatus.late,
          processingStatus: ProcessingStatus.valid,
        );
      final _FakeCache cache = _FakeCache();
      final HomeRepositoryImpl repo = HomeRepositoryImpl(
        remote: remote,
        cache: cache,
      );

      final result = await repo.getTodayAttendanceCached(
        teacherId: 'teacher-1',
        date: DateTime.now(),
      );

      expect(result.isRight(), isTrue);
      expect(remote.remoteCalls, 1);
      // Verify cache write happened.
      final dynamic cached = cache.getJson(
        'today_attendance',
        remote.cacheKey('teacher-1', DateTime.now()),
      );
      expect(cached, isNotNull);
    });

    test(
      'falls back gracefully on network error and surfaces failure',
      () async {
        final _FakeDataSource remote = _FakeDataSource()..throwNetwork = true;
        final _FakeCache cache = _FakeCache();
        final HomeRepositoryImpl repo = HomeRepositoryImpl(
          remote: remote,
          cache: cache,
        );

        final Either<Failure, dynamic> result = await repo
            .getTodayAttendanceCached(
              teacherId: 'teacher-1',
              date: DateTime.now(),
            );

        expect(result.isLeft(), isTrue);
      },
    );
  });
}
