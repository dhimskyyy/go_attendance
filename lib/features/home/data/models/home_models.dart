import 'package:flutter/foundation.dart';

import '../../../../core/constants/enums.dart';
import '../../domain/entities/school.dart';
import '../../domain/entities/today_attendance.dart';

@immutable
class SchoolModel {
  const SchoolModel({
    required this.id,
    required this.name,
    this.address,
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

  factory SchoolModel.fromJson(Map<String, dynamic> json) => SchoolModel(
    id: json['id'] as String,
    name: (json['name'] as String?) ?? '',
    address: json['address'] as String?,
    latitude: (json['latitude'] as num).toDouble(),
    longitude: (json['longitude'] as num).toDouble(),
    allowedRadiusM: (json['allowed_radius_m'] as int?) ?? 1000,
    timezone: (json['timezone'] as String?) ?? 'Asia/Jakarta',
    checkinStart: (json['checkin_start'] as String?) ?? '06:00',
    ontimeThreshold: (json['ontime_threshold'] as String?) ?? '07:15',
    checkoutStart: (json['checkout_start'] as String?) ?? '16:00',
  );

  School toEntity() => School(
    id: id,
    name: name,
    address: address,
    latitude: latitude,
    longitude: longitude,
    allowedRadiusM: allowedRadiusM,
    timezone: timezone,
    checkinStart: checkinStart,
    ontimeThreshold: ontimeThreshold,
    checkoutStart: checkoutStart,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'name': name,
    if (address != null) 'address': address,
    'latitude': latitude,
    'longitude': longitude,
    'allowed_radius_m': allowedRadiusM,
    'timezone': timezone,
    'checkin_start': checkinStart,
    'ontime_threshold': ontimeThreshold,
    'checkout_start': checkoutStart,
  };
}

@immutable
class TodayAttendanceModel {
  const TodayAttendanceModel({
    required this.attendanceDate,
    this.checkInAt,
    this.checkOutAt,
    required this.status,
    this.isLate = false,
    required this.processingStatus,
    this.distanceM,
    this.workingDurationMin,
    this.attendanceId,
  });

  final DateTime attendanceDate;
  final DateTime? checkInAt;
  final DateTime? checkOutAt;
  final AttendanceStatus status;
  final bool isLate;
  final ProcessingStatus processingStatus;
  final int? distanceM;
  final int? workingDurationMin;
  final String? attendanceId;

  factory TodayAttendanceModel.fromJson(Map<String, dynamic> json) {
    final String dateStr = json['attendance_date'] as String;
    return TodayAttendanceModel(
      attendanceDate: DateTime.parse(dateStr),
      checkInAt: json['check_in_at'] == null
          ? null
          : DateTime.parse(json['check_in_at'] as String),
      checkOutAt: json['check_out_at'] == null
          ? null
          : DateTime.parse(json['check_out_at'] as String),
      status: AttendanceStatus.fromWire(
        (json['status'] as String?) ?? 'present',
      ),
      isLate: (json['is_late'] as bool?) ?? false,
      processingStatus: ProcessingStatus.fromWire(
        (json['processing_status'] as String?) ?? 'valid',
      ),
      distanceM: json['distance_m'] as int?,
      workingDurationMin: json['working_duration_min'] as int?,
      attendanceId: json['id'] as String?,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'attendance_date': _formatDate(attendanceDate),
    if (checkInAt != null) 'check_in_at': checkInAt!.toIso8601String(),
    if (checkOutAt != null) 'check_out_at': checkOutAt!.toIso8601String(),
    'status': status.wire,
    'is_late': isLate,
    'processing_status': processingStatus.wire,
    if (distanceM != null) 'distance_m': distanceM,
    if (workingDurationMin != null) 'working_duration_min': workingDurationMin,
    if (attendanceId != null) 'id': attendanceId,
  };

  TodayAttendance toEntity() => TodayAttendance(
    attendanceDate: attendanceDate,
    checkInAt: checkInAt,
    checkOutAt: checkOutAt,
    status: status,
    isLate: isLate,
    processingStatus: processingStatus,
    distanceM: distanceM,
    workingDurationMin: workingDurationMin,
    attendanceId: attendanceId,
  );

  factory TodayAttendanceModel.fromEntity(TodayAttendance t) =>
      TodayAttendanceModel(
        attendanceDate: t.attendanceDate,
        checkInAt: t.checkInAt,
        checkOutAt: t.checkOutAt,
        status: t.status,
        isLate: t.isLate,
        processingStatus: t.processingStatus,
        distanceM: t.distanceM,
        workingDurationMin: t.workingDurationMin,
        attendanceId: t.attendanceId,
      );

  static String _formatDate(DateTime d) {
    final String y = d.year.toString().padLeft(4, '0');
    final String m = d.month.toString().padLeft(2, '0');
    final String day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }
}
