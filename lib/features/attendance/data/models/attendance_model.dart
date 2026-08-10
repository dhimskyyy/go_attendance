import 'package:flutter/foundation.dart';

import '../../../../core/constants/enums.dart';
import '../../domain/entities/attendance.dart';

@immutable
class AttendanceModel {
  const AttendanceModel({
    required this.id,
    required this.teacherId,
    required this.schoolId,
    required this.attendanceDate,
    this.checkInAt,
    this.checkOutAt,
    required this.status,
    required this.isLate,
    required this.processingStatus,
    this.checkInLat,
    this.checkInLng,
    this.checkOutLat,
    this.checkOutLng,
    this.distanceM,
    this.checkInPhotoUrl,
    this.checkOutPhotoUrl,
    this.workingDurationMin,
  });

  final String id;
  final String teacherId;
  final String schoolId;
  final DateTime attendanceDate;
  final DateTime? checkInAt;
  final DateTime? checkOutAt;
  final String status;
  final bool isLate;
  final String processingStatus;
  final double? checkInLat;
  final double? checkInLng;
  final double? checkOutLat;
  final double? checkOutLng;
  final int? distanceM;
  final String? checkInPhotoUrl;
  final String? checkOutPhotoUrl;
  final int? workingDurationMin;

  factory AttendanceModel.fromJson(Map<String, dynamic> json) =>
      AttendanceModel(
        id: json['id'] as String,
        teacherId: json['teacher_id'] as String,
        schoolId: json['school_id'] as String,
        attendanceDate: DateTime.parse(json['attendance_date'] as String),
        checkInAt: json['check_in_at'] == null
            ? null
            : DateTime.parse(json['check_in_at'] as String),
        checkOutAt: json['check_out_at'] == null
            ? null
            : DateTime.parse(json['check_out_at'] as String),
        status: (json['status'] as String?) ?? 'present',
        isLate: (json['is_late'] as bool?) ?? false,
        processingStatus: (json['processing_status'] as String?) ?? 'valid',
        checkInLat: (json['check_in_lat'] as num?)?.toDouble(),
        checkInLng: (json['check_in_lng'] as num?)?.toDouble(),
        checkOutLat: (json['check_out_lat'] as num?)?.toDouble(),
        checkOutLng: (json['check_out_lng'] as num?)?.toDouble(),
        distanceM: json['distance_m'] as int?,
        checkInPhotoUrl: json['check_in_photo_url'] as String?,
        checkOutPhotoUrl: json['check_out_photo_url'] as String?,
        workingDurationMin: json['working_duration_min'] as int?,
      );

  Attendance toEntity() => Attendance(
    id: id,
    teacherId: teacherId,
    schoolId: schoolId,
    attendanceDate: attendanceDate,
    checkInAt: checkInAt,
    checkOutAt: checkOutAt,
    status: AttendanceStatus.fromWire(status),
    isLate: isLate,
    processingStatus: ProcessingStatus.fromWire(processingStatus),
    checkInLat: checkInLat,
    checkInLng: checkInLng,
    checkOutLat: checkOutLat,
    checkOutLng: checkOutLng,
    distanceM: distanceM,
    checkInPhotoUrl: checkInPhotoUrl,
    checkOutPhotoUrl: checkOutPhotoUrl,
    workingDurationMin: workingDurationMin,
  );
}
