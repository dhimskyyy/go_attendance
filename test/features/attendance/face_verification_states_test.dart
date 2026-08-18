import 'dart:async';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_attendance/core/constants/enums.dart';
import 'package:go_attendance/core/error/failures.dart';
import 'package:go_attendance/core/theme/app_theme.dart';
import 'package:go_attendance/features/attendance/data/providers/attendance_data_providers.dart';
import 'package:go_attendance/features/attendance/domain/entities/attendance.dart';
import 'package:go_attendance/features/attendance/domain/entities/attendance_validation.dart';
import 'package:go_attendance/features/attendance/domain/repositories/attendance_repository.dart';
import 'package:go_attendance/features/attendance/domain/usecases/submit_check_in.dart';
import 'package:go_attendance/features/attendance/domain/usecases/submit_check_out.dart';
import 'package:go_attendance/features/attendance/presentation/providers/check_in_controller.dart';
import 'package:go_attendance/features/auth/domain/entities/profile.dart';
import 'package:go_attendance/features/auth/presentation/providers/auth_providers.dart';
import 'package:go_attendance/features/face/presentation/screens/face_verification_screen.dart';
import 'package:go_attendance/features/home/data/models/home_models.dart';
import 'package:go_attendance/features/home/domain/entities/school.dart';
import 'package:go_attendance/features/home/domain/entities/today_attendance.dart';
import 'package:go_attendance/features/home/domain/value_objects/geo_point.dart';
import 'package:go_attendance/features/home/presentation/providers/home_providers.dart';
import 'package:go_attendance/services/cache_service.dart';
import 'package:go_attendance/services/face_service.dart';
import 'package:go_attendance/services/location_service.dart';
import 'package:go_attendance/services/storage_service.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';

class _FakeFaceService implements FaceService {
  FaceResult? nextResult;

  @override
  CameraController? get controller => null;

  @override
  Future<void> initialize() async {}

  @override
  Future<void> dispose() async {}

  @override
  Future<FaceResult> verify({FaceDetectionConfig? config}) async {
    return nextResult ?? FaceResult(passed: true, jpegBytes: Uint8List(0));
  }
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

class _NoopCacheService implements CacheService {
  @override
  Future<void> clear(String box) async {}

  @override
  Map<String, dynamic>? getJson(String box, String key) => null;

  @override
  Future<void> putJson(
    String box,
    String key,
    Map<String, dynamic> value,
  ) async {}

  @override
  Future<void> remove(String box, String key) async {}
}

class _FakeStorageService implements StorageService {
  @override
  Future<String> uploadAttendancePhoto({
    required String teacherId,
    required DateTime attendanceDate,
    required String kind,
    required Uint8List bytes,
  }) async => '$teacherId/$kind.jpg';

  @override
  Future<String> uploadAvatar({
    required String userId,
    required Uint8List bytes,
  }) async => 'avatar.jpg';

  @override
  Future<String> signedUrl({
    required String bucket,
    required String path,
  }) async => 'https://signed/$path';
}

class _FakeAttendanceRepository implements AttendanceRepository {
  Either<Failure, Attendance>? checkOutResult;

  @override
  Future<Either<Failure, Attendance>> submitCheckIn({
    required double lat,
    required double lng,
    required int distance,
    required String photoUrl,
  }) async => Right<Failure, Attendance>(
    Attendance(
      id: 'att-1',
      teacherId: 'teacher-1',
      schoolId: 'school-1',
      attendanceDate: DateTime(2026, 8, 11),
      checkInAt: DateTime(2026, 8, 11, 7, 5),
      status: AttendanceStatus.present,
      isLate: false,
      processingStatus: ProcessingStatus.valid,
      distanceM: 0,
    ),
  );

  @override
  Future<Either<Failure, Attendance>> submitCheckOut({
    required String attendanceId,
    required double lat,
    required double lng,
    required String photoUrl,
  }) async =>
      checkOutResult ??
      Right<Failure, Attendance>(
        Attendance(
          id: 'att-1',
          teacherId: 'teacher-1',
          schoolId: 'school-1',
          attendanceDate: DateTime(2026, 8, 11),
          checkInAt: DateTime(2026, 8, 11, 7, 5),
          checkOutAt: DateTime(2026, 8, 11, 16, 17),
          status: AttendanceStatus.checkedOut,
          isLate: false,
          processingStatus: ProcessingStatus.valid,
          distanceM: 0,
          workingDurationMin: 552,
        ),
      );

  @override
  Future<Either<Failure, AttendanceValidation>> validateAttempt({
    required double lat,
    required double lng,
    required int distanceM,
    required DateTime checkInAt,
    required String teacherId,
  }) async => const Right(
    AttendanceValidation(
      valid: true,
      status: 'present',
      isLate: false,
      distanceM: 50,
      schoolTime: '07:00',
      timezone: 'Asia/Jakarta',
    ),
  );
}

void main() {
  final School sampleSchool = SchoolModel.fromJson(<String, dynamic>{
    'id': 'school-1',
    'name': 'SMA Test',
    'latitude': -6.2,
    'longitude': 106.816666,
    'allowed_radius_m': 100,
    'timezone': 'Asia/Jakarta',
    'checkin_start': '06:00',
    'ontime_threshold': '07:15',
    'checkout_start': '16:00',
  }).toEntity();

  final Profile sampleProfile = Profile(
    id: 'teacher-1',
    schoolId: 'school-1',
    role: UserRole.teacher,
    fullName: 'Test Teacher',
    email: 't@example.com',
  );

  final TodayAttendance sampleToday = TodayAttendance(
    attendanceDate: DateTime(2026, 8, 11),
    checkInAt: DateTime(2026, 8, 11, 7, 5),
    status: AttendanceStatus.present,
    processingStatus: ProcessingStatus.valid,
    distanceM: 0,
    attendanceId: 'att-1',
  );

  List<Override> buildOverrides() => <Override>[
    locationServiceProvider.overrideWithValue(_StubLocationService()),
    cacheServiceProvider.overrideWithValue(_NoopCacheService()),
    schoolProvider.overrideWith((ref) => sampleSchool),
    storageServiceProvider.overrideWithValue(_FakeStorageService()),
    attendanceRepositoryProvider.overrideWithValue(_FakeAttendanceRepository()),
    submitCheckInUseCaseProvider.overrideWith(
      (ref) => SubmitCheckIn(ref.read(attendanceRepositoryProvider)),
    ),
    submitCheckOutUseCaseProvider.overrideWith(
      (ref) => SubmitCheckOut(ref.read(attendanceRepositoryProvider)),
    ),
    currentProfileSelectorProvider.overrideWithValue(sampleProfile),
  ];

  Widget wrap({
    required _FakeFaceService face,
    String? query,
    TodayAttendance? today,
  }) {
    final GoRouter router = GoRouter(
      initialLocation: query == null ? '/face' : '/face?type=$query',
      routes: <RouteBase>[
        GoRoute(
          path: '/face',
          name: 'face',
          builder: (BuildContext context, GoRouterState state) =>
              const FaceVerificationScreen(),
        ),
        GoRoute(
          path: '/',
          name: 'home',
          builder: (BuildContext context, GoRouterState state) =>
              const Scaffold(body: Text('HOME_OK')),
        ),
      ],
    );
    return ProviderScope(
      overrides: <Override>[
        ...buildOverrides(),
        if (today != null)
          todayAttendanceProvider.overrideWith((ref) async => today),
        faceServiceProvider.overrideWithValue(face),
      ],
      child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    );
  }

  group('FaceVerificationScreen — M3 4 UI states', () {
    testWidgets(
      'face-failure state surfaces error instruction without crashing',
      (WidgetTester tester) async {
        final _FakeFaceService face = _FakeFaceService()
          ..nextResult = FaceResult(
            passed: false,
            jpegBytes: Uint8List(0),
            reason: 'Mohon tersenyum saat mengambil foto.',
          );

        await tester.pumpWidget(wrap(face: face));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        await tester.tap(find.text('Ambil Foto & Verifikasi'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        await tester.pump(const Duration(milliseconds: 50));

        expect(
          find.text('Mohon tersenyum saat mengambil foto.'),
          findsOneWidget,
        );
        // Button must be re-enabled after error.
        expect(find.text('Ambil Foto & Verifikasi'), findsOneWidget);
      },
    );

    testWidgets(
      'no-face result blocks submission and surfaces guidance (BR-17 fail-closed)',
      (WidgetTester tester) async {
        final _FakeFaceService face = _FakeFaceService()
          ..nextResult = FaceResult(
            passed: false,
            jpegBytes: Uint8List(0),
            detectedFaces: 0,
            reason: 'Posisikan wajah Anda di tengah bingkai.',
          );

        await tester.pumpWidget(wrap(face: face));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        await tester.tap(find.text('Ambil Foto & Verifikasi'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        await tester.pump(const Duration(milliseconds: 50));

        // Guidance is shown and no success dialog appears.
        expect(
          find.text('Posisikan wajah Anda di tengah bingkai.'),
          findsOneWidget,
        );
        expect(find.text('Presensi Berhasil'), findsNothing);
        // Button is re-enabled for retry.
        expect(find.text('Ambil Foto & Verifikasi'), findsOneWidget);
      },
    );

    testWidgets('success path shows "Presensi Berhasil" dialog', (
      WidgetTester tester,
    ) async {
      final _FakeFaceService face = _FakeFaceService()
        ..nextResult = FaceResult(
          passed: true,
          jpegBytes: Uint8List.fromList(<int>[1, 2, 3]),
        );

      await tester.pumpWidget(wrap(face: face));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      await tester.tap(find.text('Ambil Foto & Verifikasi'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Presensi Berhasil'), findsOneWidget);

      // Dismiss the success dialog so the autoClose Timer can be cancelled
      // and the widget tree can be disposed without pending timers.
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
    });

    testWidgets(
      'M4 checkout success path shows "Presensi Pulang Berhasil" dialog',
      (WidgetTester tester) async {
        final _FakeFaceService face = _FakeFaceService()
          ..nextResult = FaceResult(
            passed: true,
            jpegBytes: Uint8List.fromList(<int>[1, 2, 3]),
          );

        await tester.pumpWidget(
          wrap(face: face, query: 'checkout', today: sampleToday),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        await tester.tap(find.text('Ambil Foto & Verifikasi'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.text('Presensi Pulang Berhasil'), findsOneWidget);
        expect(find.textContaining('9 jam 12 menit'), findsOneWidget);

        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'M4 checkout surfaces NO_CHECKIN failure when no check-in exists',
      (WidgetTester tester) async {
        final _FakeFaceService face = _FakeFaceService()
          ..nextResult = FaceResult(
            passed: true,
            jpegBytes: Uint8List.fromList(<int>[1, 2, 3]),
          );

        final TodayAttendance noCheckIn = TodayAttendance(
          attendanceDate: DateTime(2026, 8, 11),
          status: AttendanceStatus.present,
          processingStatus: ProcessingStatus.valid,
        );

        await tester.pumpWidget(
          wrap(face: face, query: 'checkout', today: noCheckIn),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        await tester.tap(find.text('Ambil Foto & Verifikasi'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        await tester.pump(const Duration(milliseconds: 50));

        expect(
          find.text('Anda belum melakukan presensi masuk hari ini.'),
          findsOneWidget,
        );
      },
    );
  });

  // Reference the provider symbols to keep static analysis satisfied.
  // ignore: unused_local_variable
  final _ = checkInControllerProvider;
}
