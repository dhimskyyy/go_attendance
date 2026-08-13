import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_attendance/core/constants/enums.dart';
import 'package:go_attendance/features/home/data/datasources/home_remote_datasource.dart';
import 'package:go_attendance/features/home/data/models/home_models.dart';
import 'package:go_attendance/features/home/data/repositories/home_repository_impl.dart';
import 'package:go_attendance/services/cache_service.dart';

class _FakeCache implements CacheService {
  final Map<String, Map<String, dynamic>> _store =
      <String, Map<String, dynamic>>{};

  @override
  Future<void> putJson(
    String box,
    String key,
    Map<String, dynamic> value,
  ) async {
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
  List<TodayAttendanceModel> monthlyReturn = <TodayAttendanceModel>[];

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
  }) async => null;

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

void main() {
  group('HomeRepositoryImpl monthly summary logic', () {
    test(
      'counts present only once (not as both present and checked_out)',
      () async {
        final DateTime now = DateTime.now();
        final _FakeDataSource remote = _FakeDataSource()
          ..monthlyReturn = <TodayAttendanceModel>[
            TodayAttendanceModel(
              attendanceDate: now,
              checkInAt: now.subtract(const Duration(hours: 1)),
              checkOutAt: now.add(const Duration(hours: 8)),
              status: AttendanceStatus.checkedOut,
              isLate: false,
              processingStatus: ProcessingStatus.valid,
              distanceM: 100,
              workingDurationMin: 480,
            ),
          ];
        final _FakeCache cache = _FakeCache();
        final HomeRepositoryImpl repo = HomeRepositoryImpl(
          remote: remote,
          cache: cache,
        );

        final Either<dynamic, dynamic> result = await repo.fetchMonthlySummary(
          teacherId: 'teacher-1',
          month: now,
        );

        expect(result.isRight(), isTrue);
        result.fold((_) => fail('Should be right'), (summary) {
          expect(summary.present, 1, reason: 'Should count as 1 present');
          expect(
            summary.checkedOut,
            1,
            reason: 'Should count as 1 checked_out',
          );
          expect(summary.late, 0, reason: 'Should not count as late');
          expect(
            summary.total,
            2,
            reason: 'Total should be 2 (1 present + 1 checked_out)',
          );
        });
      },
    );

    test('counts late only once (not as both late and checked_out)', () async {
      final DateTime now = DateTime.now();
      final _FakeDataSource remote = _FakeDataSource()
        ..monthlyReturn = <TodayAttendanceModel>[
          TodayAttendanceModel(
            attendanceDate: now,
            checkInAt: now.subtract(const Duration(hours: 1)),
            checkOutAt: now.add(const Duration(hours: 8)),
            status: AttendanceStatus.checkedOut,
            isLate: true,
            processingStatus: ProcessingStatus.valid,
            distanceM: 100,
            workingDurationMin: 480,
          ),
        ];
      final _FakeCache cache = _FakeCache();
      final HomeRepositoryImpl repo = HomeRepositoryImpl(
        remote: remote,
        cache: cache,
      );

      final Either<dynamic, dynamic> result = await repo.fetchMonthlySummary(
        teacherId: 'teacher-1',
        month: now,
      );

      expect(result.isRight(), isTrue);
      result.fold((_) => fail('Should be right'), (summary) {
        expect(summary.present, 0, reason: 'Should not count as present');
        expect(summary.late, 1, reason: 'Should count as 1 late');
        expect(summary.checkedOut, 1, reason: 'Should count as 1 checked_out');
        expect(
          summary.total,
          2,
          reason: 'Total should be 2 (1 late + 1 checked_out)',
        );
      });
    });

    test('counts auto_checkout with present correctly', () async {
      final DateTime now = DateTime.now();
      final _FakeDataSource remote = _FakeDataSource()
        ..monthlyReturn = <TodayAttendanceModel>[
          TodayAttendanceModel(
            attendanceDate: now,
            checkInAt: now.subtract(const Duration(hours: 1)),
            checkOutAt: null,
            status: AttendanceStatus.autoCheckout,
            isLate: false,
            processingStatus: ProcessingStatus.valid,
            distanceM: 100,
          ),
        ];
      final _FakeCache cache = _FakeCache();
      final HomeRepositoryImpl repo = HomeRepositoryImpl(
        remote: remote,
        cache: cache,
      );

      final Either<dynamic, dynamic> result = await repo.fetchMonthlySummary(
        teacherId: 'teacher-1',
        month: now,
      );

      expect(result.isRight(), isTrue);
      result.fold((_) => fail('Should be right'), (summary) {
        expect(summary.present, 1, reason: 'Should count as 1 present');
        expect(
          summary.autoCheckout,
          1,
          reason: 'Should count as 1 auto_checkout',
        );
        expect(
          summary.checkedOut,
          0,
          reason: 'Should not count as checked_out',
        );
        expect(
          summary.total,
          2,
          reason: 'Total should be 2 (1 present + 1 auto_checkout)',
        );
      });
    });

    test('ignores failed_location records', () async {
      final DateTime now = DateTime.now();
      final _FakeDataSource remote = _FakeDataSource()
        ..monthlyReturn = <TodayAttendanceModel>[
          TodayAttendanceModel(
            attendanceDate: now,
            checkInAt: now.subtract(const Duration(hours: 1)),
            status: AttendanceStatus.present,
            isLate: false,
            processingStatus: ProcessingStatus.failedLocation,
            distanceM: 5000,
          ),
        ];
      final _FakeCache cache = _FakeCache();
      final HomeRepositoryImpl repo = HomeRepositoryImpl(
        remote: remote,
        cache: cache,
      );

      final Either<dynamic, dynamic> result = await repo.fetchMonthlySummary(
        teacherId: 'teacher-1',
        month: now,
      );

      expect(result.isRight(), isTrue);
      result.fold((_) => fail('Should be right'), (summary) {
        expect(summary.present, 0, reason: 'Should skip failed_location');
        expect(summary.total, 0, reason: 'Total should be 0');
      });
    });

    test('counts mixed records correctly in single month', () async {
      final DateTime now = DateTime.now();
      final _FakeDataSource remote = _FakeDataSource()
        ..monthlyReturn = <TodayAttendanceModel>[
          TodayAttendanceModel(
            attendanceDate: now,
            checkInAt: now.subtract(const Duration(hours: 1)),
            checkOutAt: now.add(const Duration(hours: 8)),
            status: AttendanceStatus.checkedOut,
            isLate: false,
            processingStatus: ProcessingStatus.valid,
          ),
          TodayAttendanceModel(
            attendanceDate: now.add(const Duration(days: 1)),
            checkInAt: now.add(const Duration(days: 1, hours: 1)),
            checkOutAt: null,
            status: AttendanceStatus.late,
            isLate: true,
            processingStatus: ProcessingStatus.valid,
          ),
          TodayAttendanceModel(
            attendanceDate: now.add(const Duration(days: 2)),
            checkInAt: now.add(const Duration(days: 2, hours: 1)),
            status: AttendanceStatus.autoCheckout,
            isLate: true,
            processingStatus: ProcessingStatus.valid,
          ),
        ];
      final _FakeCache cache = _FakeCache();
      final HomeRepositoryImpl repo = HomeRepositoryImpl(
        remote: remote,
        cache: cache,
      );

      final Either<dynamic, dynamic> result = await repo.fetchMonthlySummary(
        teacherId: 'teacher-1',
        month: now,
      );

      expect(result.isRight(), isTrue);
      result.fold((_) => fail('Should be right'), (summary) {
        expect(summary.present, 1, reason: '1 present (day 1)');
        expect(summary.late, 2, reason: '2 late (day 2 + day 3)');
        expect(summary.checkedOut, 1, reason: '1 checked_out (day 1)');
        expect(summary.autoCheckout, 1, reason: '1 auto_checkout (day 3)');
        expect(summary.total, 5, reason: 'Total should be 5 (1+2+1+1)');
      });
    });
  });
}
