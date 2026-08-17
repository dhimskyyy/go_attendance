import '../../../../core/constants/enums.dart';
import '../../domain/entities/today_attendance_item.dart';

class TodayAttendanceModel {
  const TodayAttendanceModel({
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

  factory TodayAttendanceModel.fromJson(Map<String, dynamic> json) {
    return TodayAttendanceModel(
      attendanceId: json['id'] as String,
      teacherId: json['teacher_id'] as String,
      teacherName: json['full_name'] as String? ?? 'Unknown',
      teacherNip: json['nip'] as String?,
      teacherAvatarUrl: json['avatar_url'] as String?,
      status: AttendanceStatus.fromWire(
        (json['status'] as String?) ?? 'present',
      ),
      isLate: (json['is_late'] as bool?) ?? false,
      checkInAt: json['check_in_at'] == null
          ? null
          : DateTime.parse(json['check_in_at'] as String),
      checkOutAt: json['check_out_at'] == null
          ? null
          : DateTime.parse(json['check_out_at'] as String),
      distanceM: json['distance_m'] as int?,
      processingStatus: ProcessingStatus.fromWire(
        (json['processing_status'] as String?) ?? 'valid',
      ),
    );
  }

  TodayAttendanceItem toEntity() => TodayAttendanceItem(
    attendanceId: attendanceId,
    teacherId: teacherId,
    teacherName: teacherName,
    teacherNip: teacherNip,
    teacherAvatarUrl: teacherAvatarUrl,
    status: status,
    isLate: isLate,
    checkInAt: checkInAt,
    checkOutAt: checkOutAt,
    distanceM: distanceM,
    processingStatus: processingStatus,
  );
}
