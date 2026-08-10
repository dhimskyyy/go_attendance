import 'package:flutter/foundation.dart';

import '../../../../core/constants/enums.dart';

@immutable
class Attendance {
  const Attendance({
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
  final AttendanceStatus status;
  final bool isLate;
  final ProcessingStatus processingStatus;
  final double? checkInLat;
  final double? checkInLng;
  final double? checkOutLat;
  final double? checkOutLng;
  final int? distanceM;
  final String? checkInPhotoUrl;
  final String? checkOutPhotoUrl;
  final int? workingDurationMin;

  bool get hasCheckedIn => checkInAt != null;
  bool get hasCheckedOut => checkOutAt != null;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Attendance &&
          other.id == id &&
          other.teacherId == teacherId &&
          other.schoolId == schoolId &&
          other.attendanceDate == attendanceDate &&
          other.checkInAt == checkInAt &&
          other.checkOutAt == checkOutAt &&
          other.status == status &&
          other.isLate == isLate &&
          other.processingStatus == processingStatus &&
          other.checkInLat == checkInLat &&
          other.checkInLng == checkInLng &&
          other.checkOutLat == checkOutLat &&
          other.checkOutLng == checkOutLng &&
          other.distanceM == distanceM &&
          other.checkInPhotoUrl == checkInPhotoUrl &&
          other.checkOutPhotoUrl == checkOutPhotoUrl &&
          other.workingDurationMin == workingDurationMin;

  @override
  int get hashCode => Object.hashAll(<Object?>[
    id,
    teacherId,
    schoolId,
    attendanceDate,
    checkInAt,
    checkOutAt,
    status,
    isLate,
    processingStatus,
    checkInLat,
    checkInLng,
    checkOutLat,
    checkOutLng,
    distanceM,
    checkInPhotoUrl,
    checkOutPhotoUrl,
    workingDurationMin,
  ]);
}
