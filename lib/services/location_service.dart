import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../core/error/exceptions.dart' as app_exc;
import '../core/utils/geo_utils.dart';

/// Snapshot of a device position in WGS-84 decimal degrees.
class GeoPoint {
  const GeoPoint({
    required this.lat,
    required this.lng,
    this.accuracyMeters,
    this.isMocked = false,
  });

  factory GeoPoint.fromPosition(Position p) => GeoPoint(
        lat: p.latitude,
        lng: p.longitude,
        accuracyMeters: p.accuracy,
        isMocked: p.isMocked,
      );

  final double lat;
  final double lng;
  final double? accuracyMeters;
  final bool isMocked;

  /// Haversine distance in meters to [other].
  double distanceTo(GeoPoint other) =>
      haversineMeters(lat, lng, other.lat, other.lng);

  @override
  String toString() => 'GeoPoint($lat, $lng, accuracy=$accuracyMeters)';
}

abstract interface class LocationService {
  Future<GeoPoint> current();
  Stream<GeoPoint> stream();
  Future<bool> isServiceEnabled();
  Future<LocationPermission> ensurePermission();
}

class GeolocatorLocationService implements LocationService {
  GeolocatorLocationService({
    GeolocatorPlatform? platform,
    LocationSettings? settings,
  })  : _platform = platform ?? GeolocatorPlatform.instance,
        _settings = settings ??
            const LocationSettings(
              accuracy: LocationAccuracy.high,
              distanceFilter: 5,
            );

  final GeolocatorPlatform _platform;
  final LocationSettings _settings;

  @override
  Future<bool> isServiceEnabled() async {
    final bool enabled = await _platform.isLocationServiceEnabled();
    if (!enabled) {
      throw app_exc.LocationServiceDisabledException(
        'Location services are disabled on this device.',
      );
    }
    return true;
  }

  @override
  Future<LocationPermission> ensurePermission() async {
    LocationPermission permission = await _platform.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await _platform.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) {
      throw app_exc.LocationPermissionDeniedException(
        'Location permission is permanently denied.',
      );
    }
    if (permission == LocationPermission.denied) {
      throw app_exc.LocationPermissionDeniedException(
        'Location permission was denied.',
      );
    }
    return permission;
  }

  @override
  Future<GeoPoint> current() async {
    await isServiceEnabled();
    await ensurePermission();

    try {
      final Position p = await _platform.getCurrentPosition(
        locationSettings: _settings,
      );
      if (p.isMocked) {
        throw app_exc.MockLocationDetectedException(
          'Mock location detected; please disable mock locations.',
        );
      }
      return GeoPoint.fromPosition(p);
    } on app_exc.AppException {
      rethrow;
    } catch (e) {
      throw app_exc.LocationServiceDisabledException(
        'Failed to get location: $e',
      );
    }
  }

  @override
  Stream<GeoPoint> stream() {
    return _platform
        .getPositionStream(locationSettings: _settings)
        .map(GeoPoint.fromPosition);
  }
}

/// DI seam — overridden in tests with fakes.
final Provider<LocationService> locationServiceProvider =
    Provider<LocationService>(
  (Ref ref) => GeolocatorLocationService(),
);
