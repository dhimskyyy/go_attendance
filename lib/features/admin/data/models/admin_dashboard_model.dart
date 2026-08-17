import '../../domain/entities/admin_dashboard.dart';
import 'recent_checkin_model.dart';

class AdminDashboardModel {
  const AdminDashboardModel({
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

  factory AdminDashboardModel.fromJson(Map<String, dynamic> json) {
    final int present = (json['present_today'] as int?) ?? 0;
    final int late = (json['late_today'] as int?) ?? 0;
    final int absent = (json['absent_today'] as int?) ?? 0;
    final int auto = (json['auto_checkout_today'] as int?) ?? 0;
    final int total = (json['total_teachers'] as int?) ?? 0;

    final List<dynamic> recent = (json['recent_checkins'] as List?) ?? [];
    final checkIns = recent
        .map((e) => RecentCheckInModel.fromJson(e as Map<String, dynamic>).toEntity())
        .toList();

    return AdminDashboardModel(
      totalTeachers: total,
      presentToday: present,
      lateToday: late,
      absentToday: absent,
      autoCheckoutToday: auto,
      recentCheckIns: checkIns,
    );
  }

  AdminDashboard toEntity() => AdminDashboard(
    totalTeachers: totalTeachers,
    presentToday: presentToday,
    lateToday: lateToday,
    absentToday: absentToday,
    autoCheckoutToday: autoCheckoutToday,
    recentCheckIns: recentCheckIns,
  );
}
