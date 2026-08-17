import '../../../history/domain/entities/attendance_history_item.dart';

class TeacherDetail {
  const TeacherDetail({
    required this.id,
    required this.fullName,
    required this.nip,
    required this.position,
    required this.avatarUrl,
    required this.email,
    required this.phone,
    required this.presentCount,
    required this.lateCount,
    required this.autoCheckoutCount,
    required this.absentCount,
    required this.recentHistory,
  });

  final String id;
  final String fullName;
  final String? nip;
  final String? position;
  final String? avatarUrl;
  final String email;
  final String? phone;
  final int presentCount;
  final int lateCount;
  final int autoCheckoutCount;
  final int absentCount;
  final List<AttendanceHistoryItem> recentHistory;

  int get totalAttendance =>
      presentCount + lateCount + autoCheckoutCount + absentCount;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TeacherDetail &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;
}
