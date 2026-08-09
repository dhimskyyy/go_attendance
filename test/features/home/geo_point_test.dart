import 'package:flutter_test/flutter_test.dart';
import 'package:go_attendance/features/home/domain/value_objects/geo_point.dart';

void main() {
  group('GeoPoint.distanceTo', () {
    test('returns zero for identical coordinates', () {
      const p = GeoPoint(lat: -6.2, lng: 106.816666);

      expect(p.distanceTo(p), closeTo(0, 0.001));
    });

    test('calculates Haversine distance in meters', () {
      const jakarta = GeoPoint(lat: -6.200000, lng: 106.816666);
      const nearby = GeoPoint(lat: -6.201000, lng: 106.816666);

      expect(jakarta.distanceTo(nearby), closeTo(111.19, 1.0));
    });
  });
}
