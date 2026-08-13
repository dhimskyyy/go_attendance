import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_attendance/core/theme/app_theme.dart';
import 'package:go_attendance/features/attendance/presentation/screens/check_in_screen.dart';
import 'package:go_attendance/features/face/presentation/screens/face_verification_screen.dart';
import 'package:go_attendance/features/home/data/models/home_models.dart';
import 'package:go_attendance/features/home/domain/entities/school.dart';
import 'package:go_attendance/features/home/domain/value_objects/geo_point.dart';
import 'package:go_attendance/features/home/presentation/providers/home_providers.dart';
import 'package:go_attendance/services/cache_service.dart';
import 'package:go_attendance/services/face_service.dart';
import 'package:go_attendance/services/location_service.dart';
import 'package:geolocator/geolocator.dart';
import 'package:camera/camera.dart';
import 'package:timezone/data/latest.dart' as tz;

class _FakeFaceService implements FaceService {
  bool initCalled = false;
  bool disposeCalled = false;
  FaceResult? nextResult;

  @override
  CameraController? get controller => null;

  @override
  Future<void> initialize() async {
    initCalled = true;
  }

  @override
  Future<void> dispose() async {
    disposeCalled = true;
  }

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

void main() {
  setUpAll(() {
    tz.initializeTimeZones();
  });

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

  group('CheckInScreen Widgets', () {
    testWidgets('renders map and proceeds to face verification when allowed', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            schoolProvider.overrideWith((ref) => sampleSchool),
            locationStreamProvider.overrideWith(
              (_) => Stream<GeoPoint>.value(
                const GeoPoint(lat: -6.2, lng: 106.816666),
              ),
            ),
            showMapProvider.overrideWithValue(false),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const CheckInScreen(),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Confirm Geofence Location'), findsOneWidget);
      expect(find.text('Proceed to Face Verification'), findsOneWidget);
    });

    testWidgets('rejects out-of-range check-in before face verification', (
      WidgetTester tester,
    ) async {
      final School alwaysOpenSchool = SchoolModel.fromJson(<String, dynamic>{
        'id': 'school-1',
        'name': 'SMA Test',
        'latitude': -6.2,
        'longitude': 106.816666,
        'allowed_radius_m': 100,
        'timezone': 'Asia/Jakarta',
        'checkin_start': '00:00',
        'ontime_threshold': '07:15',
        'checkout_start': '16:00',
      }).toEntity();

      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            schoolProvider.overrideWith((ref) => alwaysOpenSchool),
            locationStreamProvider.overrideWith(
              (_) => Stream<GeoPoint>.value(
                const GeoPoint(lat: -6.25, lng: 106.816666),
              ),
            ),
            showMapProvider.overrideWithValue(false),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const CheckInScreen(),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Text &&
              (widget.data ?? '').contains('Anda berada di luar jangkauan'),
        ),
        findsOneWidget,
      );
      final FilledButton button = tester.widget(find.byType(FilledButton));
      expect(button.onPressed, isNotNull);

      await tester.tap(find.byType(FilledButton));
      await tester.pump();

      expect(find.byType(SnackBar), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(SnackBar),
          matching: find.text('Anda berada di luar jangkauan, mohon coba lagi'),
        ),
        findsOneWidget,
      );
    });
  });

  group('FaceVerificationScreen Widgets', () {
    testWidgets('renders loader and displays liveness prompt steps', (
      WidgetTester tester,
    ) async {
      final fakeFace = _FakeFaceService();

      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            faceServiceProvider.overrideWithValue(fakeFace),
            locationServiceProvider.overrideWithValue(_StubLocationService()),
            cacheServiceProvider.overrideWithValue(_NoopCacheService()),
            schoolProvider.overrideWith((ref) => sampleSchool),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const FaceVerificationScreen(),
          ),
        ),
      );

      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      // Verify start called
      expect(fakeFace.initCalled, isTrue);

      await tester.pump(const Duration(milliseconds: 500));

      expect(
        find.text('Posisikan wajah Anda di tengah bingkai dan tersenyumlah.'),
        findsOneWidget,
      );
      expect(find.text('Ambil Foto & Verifikasi'), findsOneWidget);
    });
  });
}
