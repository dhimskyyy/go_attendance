import '../../../../core/utils/geo_utils.dart';

class GeoPoint {
  const GeoPoint({
    required this.lat,
    required this.lng,
    this.accuracyMeters,
    this.isMocked = false,
  });

  final double lat;
  final double lng;
  final double? accuracyMeters;
  final bool isMocked;

  double distanceTo(GeoPoint other) =>
      haversineMeters(lat, lng, other.lat, other.lng);
}
