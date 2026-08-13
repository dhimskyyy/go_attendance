import 'package:flutter/foundation.dart';

import '../../../../core/constants/enums.dart';

@immutable
class AttendanceHistoryItem {
  const AttendanceHistoryItem({
    required this.id,
    required this.date,
    required this.checkInAt,
    required this.checkOutAt,
    required this.status,
    required this.isLate,
    required this.distanceM,
    required this.workingDurationMin,
    required this.checkInPhotoUrl,
    required this.checkOutPhotoUrl,
    required this.processingStatus,
  });

  final String id;
  final DateTime date;
  final DateTime? checkInAt;
  final DateTime? checkOutAt;
  final AttendanceStatus status;
  final bool isLate;
  final int? distanceM;
  final int? workingDurationMin;
  final String? checkInPhotoUrl;
  final String? checkOutPhotoUrl;
  final ProcessingStatus processingStatus;

  bool get hasCheckedIn => checkInAt != null;
  bool get hasCheckedOut => checkOutAt != null;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AttendanceHistoryItem &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          date == other.date &&
          checkInAt == other.checkInAt &&
          checkOutAt == other.checkOutAt &&
          status == other.status &&
          isLate == other.isLate;

  @override
  int get hashCode => id.hashCode ^ date.hashCode ^ status.hashCode;
}
