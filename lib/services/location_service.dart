import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../core/error/exceptions.dart' as app_exc;
import '../features/home/domain/value_objects/geo_point.dart';

GeoPoint _geoPointFromPosition(Position p) => GeoPoint(
      lat: p.latitude,
      lng: p.longitude,
      accuracyMeters: p.accuracy,
      isMocked: p.isMocked,
    );

abstract interface class LocationService {
  Future<GeoPoint> current();
  Stream<GeoPoint> stream();
  Future<bool> isServiceEnabled();
  Future<LocationPermission> ensurePermission();
  Future<bool> openSettings();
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
      final Position p = await _platform
          .getCurrentPosition(
            locationSettings: _settings,
          )
          .timeout(const Duration(seconds: 10));
      if (p.isMocked) {
        throw app_exc.MockLocationDetectedException(
          'Mock location detected; please disable mock locations.',
        );
      }
      return _geoPointFromPosition(p);
    } on TimeoutException {
      throw app_exc.LocationServiceDisabledException(
        'Request location timed out. Please check your GPS signal.',
      );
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
        .map((Position p) {
      if (p.isMocked) {
        throw app_exc.MockLocationDetectedException(
          'Mock location detected; please disable mock locations.',
        );
      }
      return _geoPointFromPosition(p);
    });
  }

  @override
  Future<bool> openSettings() => _platform.openAppSettings();
}

/// DI seam — overridden in tests with fakes.
final Provider<LocationService> locationServiceProvider =
    Provider<LocationService>(
  (Ref ref) => GeolocatorLocationService(),
);
