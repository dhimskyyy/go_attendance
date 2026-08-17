import '../../domain/entities/admin_dashboard.dart';

class RecentCheckInModel {
  const RecentCheckInModel({
    required this.attendanceId,
    required this.teacherName,
    required this.teacherNip,
    required this.status,
    required this.checkInAt,
    required this.distanceM,
  });

  final String attendanceId;
  final String teacherName;
  final String? teacherNip;
  final String status;
  final DateTime checkInAt;
  final int? distanceM;

  factory RecentCheckInModel.fromJson(Map<String, dynamic> json) {
    return RecentCheckInModel(
      attendanceId: json['id'] as String,
      teacherName: json['full_name'] as String? ?? 'Unknown',
      teacherNip: json['nip'] as String?,
      status: (json['status'] as String?) ?? 'present',
      checkInAt: DateTime.parse(json['check_in_at'] as String),
      distanceM: json['distance_m'] as int?,
    );
  }

  RecentCheckIn toEntity() => RecentCheckIn(
    attendanceId: attendanceId,
    teacherName: teacherName,
    teacherNip: teacherNip,
    status: status,
    checkInAt: checkInAt,
    distanceM: distanceM,
  );
}
