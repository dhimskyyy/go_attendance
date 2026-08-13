import 'package:flutter/foundation.dart';

import '../../../../core/constants/enums.dart';

@immutable
class TodayAttendance {
  const TodayAttendance({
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

  bool get hasCheckedIn => checkInAt != null;
  bool get hasCheckedOut =>
      checkOutAt != null || status == AttendanceStatus.autoCheckout;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TodayAttendance &&
          other.attendanceDate == attendanceDate &&
          other.checkInAt == checkInAt &&
          other.checkOutAt == checkOutAt &&
          other.status == status &&
          other.isLate == isLate &&
          other.processingStatus == processingStatus &&
          other.distanceM == distanceM &&
          other.workingDurationMin == workingDurationMin &&
          other.attendanceId == attendanceId;

  @override
  int get hashCode => Object.hash(
    attendanceDate,
    checkInAt,
    checkOutAt,
    status,
    isLate,
    processingStatus,
    distanceM,
    workingDurationMin,
    attendanceId,
  );
}
