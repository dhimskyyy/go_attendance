import '../../../../core/constants/enums.dart';

class TodayAttendanceItem {
  const TodayAttendanceItem({
    required this.attendanceId,
    required this.teacherId,
    required this.teacherName,
    required this.teacherNip,
    required this.teacherAvatarUrl,
    required this.status,
    required this.isLate,
    required this.checkInAt,
    required this.checkOutAt,
    required this.distanceM,
    required this.processingStatus,
  });

  final String attendanceId;
  final String teacherId;
  final String teacherName;
  final String? teacherNip;
  final String? teacherAvatarUrl;
  final AttendanceStatus status;
  final bool isLate;
  final DateTime? checkInAt;
  final DateTime? checkOutAt;
  final int? distanceM;
  final ProcessingStatus processingStatus;

  bool get hasCheckedIn => checkInAt != null;
  bool get hasCheckedOut => checkOutAt != null;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TodayAttendanceItem &&
          runtimeType == other.runtimeType &&
          attendanceId == other.attendanceId;

  @override
  int get hashCode => attendanceId.hashCode;
}
