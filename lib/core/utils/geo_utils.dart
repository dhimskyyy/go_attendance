import 'dart:math' as math;

/// Earth radius in meters (Haversine).
const double kEarthRadiusMeters = 6371000.0;

double degreesToRadians(double degrees) => degrees * math.pi / 180.0;

double radiansToDegrees(double radians) => radians * 180.0 / math.pi;

/// Haversine distance between two latitude/longitude points in meters.
///
/// Matches the formula documented in PRD §20.2 and used by both the client
/// (for live UI feedback) and verified independently on the server side.
double haversineMeters(double lat1, double lng1, double lat2, double lng2) {
  final double phi1 = degreesToRadians(lat1);
  final double phi2 = degreesToRadians(lat2);
  final double dPhi = degreesToRadians(lat2 - lat1);
  final double dLambda = degreesToRadians(lng2 - lng1);

  final double a =
      math.sin(dPhi / 2) * math.sin(dPhi / 2) +
      math.cos(phi1) *
          math.cos(phi2) *
          math.sin(dLambda / 2) *
          math.sin(dLambda / 2);
  final double c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));

  return kEarthRadiusMeters * c;
}
