import 'package:flutter_test/flutter_test.dart';
import 'package:go_attendance/core/utils/date_time_utils.dart';
import 'package:go_attendance/features/home/domain/entities/school.dart';
import 'package:go_attendance/features/home/domain/value_objects/geo_point.dart';
import 'package:timezone/data/latest.dart' as tz;

void main() {
  setUpAll(() {
    tz.initializeTimeZones();
  });

  group('Check-in Time Gating Rules', () {
    const String timezone = 'Asia/Jakarta'; // GMT+7

    test('05:59:00 UTC+7 is NOT allowed', () {
      // 05:59:00 UTC+7 is 22:59:00 UTC (previous day)
      final DateTime time = DateTime.utc(2026, 8, 9, 22, 59, 0);
      expect(DateTimeUtils.isCheckInAllowed(time, timezone), isFalse);
    });

    test('06:00:00 UTC+7 IS allowed', () {
      // 06:00:00 UTC+7 is 23:00:00 UTC (previous day)
      final DateTime time = DateTime.utc(2026, 8, 9, 23, 0, 0);
      expect(DateTimeUtils.isCheckInAllowed(time, timezone), isTrue);
    });

    test('07:15:00 UTC+7 is NOT late', () {
      // 07:15:00 UTC+7 is 00:15:00 UTC
      final DateTime time = DateTime.utc(2026, 8, 10, 0, 15, 0);
      expect(DateTimeUtils.isCheckInLate(time, timezone), isFalse);
    });

    test('07:16:00 UTC+7 IS late', () {
      // 07:16:00 UTC+7 is 00:16:00 UTC
      final DateTime time = DateTime.utc(2026, 8, 10, 0, 16, 0);
      expect(DateTimeUtils.isCheckInLate(time, timezone), isTrue);
    });
  });

  group('Geofence Boundary Rules', () {
    const school = School(
      id: 'school-1',
      name: 'SMA Test',
      address: 'Test Addr',
      latitude: -6.200000,
      longitude: 106.816666,
      allowedRadiusM: 100,
      timezone: 'Asia/Jakarta',
      checkinStart: '06:00',
      ontimeThreshold: '07:15',
      checkoutStart: '16:00',
    );

    test('within geofence radius boundary is inside', () {
      const GeoPoint userPoint = GeoPoint(
        lat: -6.2008,
        lng: 106.816666,
      ); // ~88.9m away
      final double distance = GeoPoint(
        lat: school.latitude,
        lng: school.longitude,
      ).distanceTo(userPoint);
      expect(distance <= school.allowedRadiusM, isTrue);
    });

    test('exceeding geofence radius boundary is outside', () {
      const GeoPoint userPoint = GeoPoint(
        lat: -6.201,
        lng: 106.816666,
      ); // ~111.2m away
      final double distance = GeoPoint(
        lat: school.latitude,
        lng: school.longitude,
      ).distanceTo(userPoint);
      expect(distance <= school.allowedRadiusM, isFalse);
    });
  });
}
