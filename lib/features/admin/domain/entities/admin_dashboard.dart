class AdminDashboard {
  const AdminDashboard({
    required this.totalTeachers,
    required this.presentToday,
    required this.lateToday,
    required this.absentToday,
    required this.autoCheckoutToday,
    required this.recentCheckIns,
  });

  final int totalTeachers;
  final int presentToday;
  final int lateToday;
  final int absentToday;
  final int autoCheckoutToday;
  final List<RecentCheckIn> recentCheckIns;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AdminDashboard &&
          runtimeType == other.runtimeType &&
          totalTeachers == other.totalTeachers &&
          presentToday == other.presentToday &&
          lateToday == other.lateToday &&
          absentToday == other.absentToday;

  @override
  int get hashCode =>
      totalTeachers.hashCode ^
      presentToday.hashCode ^
      lateToday.hashCode ^
      absentToday.hashCode;
}

class RecentCheckIn {
  const RecentCheckIn({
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

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RecentCheckIn &&
          runtimeType == other.runtimeType &&
          attendanceId == other.attendanceId;

  @override
  int get hashCode => attendanceId.hashCode;
}
