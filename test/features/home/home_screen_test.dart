import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_attendance/core/constants/enums.dart';
import 'package:go_attendance/core/network/connectivity_service.dart';
import 'package:go_attendance/core/theme/app_theme.dart';
import 'package:go_attendance/features/auth/domain/entities/profile.dart';
import 'package:go_attendance/features/auth/presentation/providers/auth_providers.dart';
import 'package:go_attendance/features/home/data/datasources/home_remote_datasource.dart';
import 'package:go_attendance/features/home/data/models/home_models.dart';
import 'package:go_attendance/features/home/domain/value_objects/geo_point.dart';
import 'package:go_attendance/features/home/presentation/providers/home_providers.dart';
import 'package:go_attendance/core/error/exceptions.dart' as app_exc;
import 'package:go_attendance/features/home/presentation/screens/home_screen.dart';
import 'package:go_attendance/services/cache_service.dart';
import 'package:go_attendance/services/location_service.dart';
import 'package:geolocator/geolocator.dart';
import 'package:timezone/data/latest.dart' as tz;

class _StubDataSource implements HomeDataSource {
  final SchoolModel school;
  final TodayAttendanceModel? today;
  final List<TodayAttendanceModel> monthly;

  _StubDataSource({required this.school, this.today})
    : monthly = const <TodayAttendanceModel>[];

  @override
  Future<SchoolModel> fetchSchool(String schoolId) async => school;

  @override
  Future<TodayAttendanceModel?> fetchTodayAttendance({
    required String teacherId,
    required DateTime date,
  }) async => today;

  @override
  Future<List<TodayAttendanceModel>> fetchMonthlyAttendance({
    required String teacherId,
    required DateTime month,
  }) async => monthly;

  @override
  Future<bool> isOnline() async => true;

  @override
  String cacheKey(String teacherId, DateTime date) =>
      '${teacherId}_${date.year}-${date.month}-${date.day}';

  @override
  String get todayBoxName => 'today_attendance';
}

class _StubLocationService implements LocationService {
  @override
  Future<bool> isServiceEnabled() async => true;

  @override
  Future<LocationPermission> ensurePermission() async =>
      LocationPermission.always;

  @override
  Future<GeoPoint> current() async =>
      const GeoPoint(lat: -6.2, lng: 106.816666);

  @override
  Stream<GeoPoint> stream() =>
      Stream<GeoPoint>.value(const GeoPoint(lat: -6.2, lng: 106.816666));

  @override
  Future<bool> openSettings() async => true;
}

class _DenyLocationService implements LocationService {
  @override
  Future<bool> isServiceEnabled() async {
    throw app_exc.LocationServiceDisabledException('disabled');
  }

  @override
  Future<LocationPermission> ensurePermission() async {
    throw app_exc.LocationPermissionDeniedException('denied');
  }

  @override
  Future<GeoPoint> current() async =>
      throw app_exc.LocationPermissionDeniedException('denied');

  @override
  Stream<GeoPoint> stream() {
    return Stream<GeoPoint>.error(
      app_exc.LocationPermissionDeniedException('denied'),
    );
  }

  @override
  Future<bool> openSettings() async => true;
}

class _NoopCacheService implements CacheService {
  final Map<String, Map<String, dynamic>> store =
      <String, Map<String, dynamic>>{};

  @override
  Future<void> clear(String box) async => store.clear();

  @override
  Map<String, dynamic>? getJson(String box, String key) => store['$box/$key'];

  @override
  Future<void> putJson(
    String box,
    String key,
    Map<String, dynamic> value,
  ) async {
    store['$box/$key'] = value;
  }

  @override
  Future<void> remove(String box, String key) async {
    store.remove('$box/$key');
  }
}

class _StubConnectivityService implements ConnectivityService {
  @override
  Stream<bool> onChange() => const Stream<bool>.empty();

  @override
  Future<bool> isOnline() async => true;
}

class _OfflineConnectivityService implements ConnectivityService {
  @override
  Stream<bool> onChange() => Stream<bool>.value(false);

  @override
  Future<bool> isOnline() async => false;
}

void main() {
  setUpAll(tz.initializeTimeZones);

  final SchoolModel sampleSchool = SchoolModel.fromJson(<String, dynamic>{
    'id': 'school-1',
    'name': 'SMA Test',
    'latitude': -6.2,
    'longitude': 106.816666,
    'allowed_radius_m': 100,
    'timezone': 'Asia/Jakarta',
    'checkin_start': '06:00',
    'ontime_threshold': '07:15',
    'checkout_start': '16:00',
  });

  Profile sampleProfile({UserRole role = UserRole.teacher}) => Profile(
    id: 'teacher-1',
    schoolId: 'school-1',
    role: role,
    fullName: 'Sari Tester',
    email: 'sari@test.com',
  );

  Future<void> pumpHome(
    WidgetTester tester, {
    required _StubDataSource dataSource,
    LocationService? location,
    ConnectivityService? connectivity,
    Profile? profile,
  }) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    profile ??= sampleProfile();
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          homeRemoteDataSourceProvider.overrideWithValue(dataSource),
          locationServiceProvider.overrideWithValue(
            location ?? _StubLocationService(),
          ),
          connectivityServiceProvider.overrideWithValue(
            connectivity ?? _StubConnectivityService(),
          ),
          cacheServiceProvider.overrideWithValue(_NoopCacheService()),
          showMapProvider.overrideWithValue(false),
          currentProfileSelectorProvider.overrideWith((_) => profile),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const HomeScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  group('HomeScreen 4 states', () {
    testWidgets('renders success state when today = present + in range', (
      WidgetTester tester,
    ) async {
      await pumpHome(
        tester,
        dataSource: _StubDataSource(
          school: sampleSchool,
          today: TodayAttendanceModel(
            attendanceDate: DateTime.now(),
            checkInAt: DateTime.now().subtract(const Duration(hours: 1)),
            status: AttendanceStatus.present,
            processingStatus: ProcessingStatus.valid,
          ),
        ),
      );

      expect(find.text('Dashboard'), findsOneWidget);
      expect(find.text('Checked in · On time'), findsOneWidget);
      expect(find.textContaining('In range'), findsOneWidget);
      expect(find.text('Check in'), findsOneWidget);
      expect(find.text('Check out'), findsOneWidget);
    });

    testWidgets(
      'renders late card for a late day without check-in (no photo)',
      (WidgetTester tester) async {
        await pumpHome(
          tester,
          dataSource: _StubDataSource(
            school: sampleSchool,
            today: TodayAttendanceModel(
              attendanceDate: DateTime.now(),
              status: AttendanceStatus.late,
              isLate: true,
              processingStatus: ProcessingStatus.valid,
              attendanceId: 'att-late',
            ),
          ),
        );

        expect(find.text('Terlambat'), findsWidgets);
        expect(
          find.text('Tidak melakukan presensi masuk hari ini.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'shows already checked in dialog when clicking check-in button if already checked in',
      (WidgetTester tester) async {
        await pumpHome(
          tester,
          dataSource: _StubDataSource(
            school: sampleSchool,
            today: TodayAttendanceModel(
              attendanceDate: DateTime.now(),
              checkInAt: DateTime.now().subtract(const Duration(hours: 2)),
              status: AttendanceStatus.present,
              processingStatus: ProcessingStatus.valid,
            ),
          ),
        );

        final Finder checkIn = find.widgetWithText(FilledButton, 'Check in');
        await tester.tap(checkIn);
        await tester.pumpAndSettle();

        expect(find.text('Informasi Presensi'), findsOneWidget);
        expect(
          find.textContaining('Anda sudah check in hari ini'),
          findsOneWidget,
        );
      },
    );

    testWidgets('renders error retry when school fetch fails', (
      WidgetTester tester,
    ) async {
      await pumpHome(
        tester,
        dataSource: _StubDataSource(
          school: sampleSchool,
          today: TodayAttendanceModel(
            attendanceDate: DateTime.now(),
            status: AttendanceStatus.present,
            processingStatus: ProcessingStatus.valid,
          ),
        ),
        location: _DenyLocationService(),
      );

      await tester.drag(find.byType(ListView), const Offset(0, -600));
      await tester.pump();
      expect(find.text('Open location settings'), findsOneWidget);
    });

    testWidgets('shows offline banner when connectivity is false', (
      WidgetTester tester,
    ) async {
      await pumpHome(
        tester,
        dataSource: _StubDataSource(
          school: sampleSchool,
          today: TodayAttendanceModel(
            attendanceDate: DateTime.now(),
            status: AttendanceStatus.present,
            processingStatus: ProcessingStatus.valid,
          ),
        ),
        connectivity: _OfflineConnectivityService(),
      );

      expect(
        find.text('You are offline. Cached data is shown.'),
        findsOneWidget,
      );
    });
  });
}
