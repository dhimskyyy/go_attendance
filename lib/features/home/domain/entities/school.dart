import 'package:flutter/foundation.dart';

@immutable
class School {
  const School({
    required this.id,
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.allowedRadiusM,
    required this.timezone,
    required this.checkinStart,
    required this.ontimeThreshold,
    required this.checkoutStart,
  });

  final String id;
  final String name;
  final String? address;
  final double latitude;
  final double longitude;
  final int allowedRadiusM;
  final String timezone;
  final String checkinStart;
  final String ontimeThreshold;
  final String checkoutStart;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is School &&
          other.id == id &&
          other.name == name &&
          other.address == address &&
          other.latitude == latitude &&
          other.longitude == longitude &&
          other.allowedRadiusM == allowedRadiusM &&
          other.timezone == timezone &&
          other.checkinStart == checkinStart &&
          other.ontimeThreshold == ontimeThreshold &&
          other.checkoutStart == checkoutStart;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    address,
    latitude,
    longitude,
    allowedRadiusM,
    timezone,
    checkinStart,
    ontimeThreshold,
    checkoutStart,
  );
}
