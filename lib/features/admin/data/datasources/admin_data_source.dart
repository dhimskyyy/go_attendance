import '../models/admin_dashboard_model.dart';
import '../models/admin_teacher_model.dart';
import '../models/monthly_stat_model.dart';
import '../models/recap_item_model.dart';
import '../models/today_attendance_model.dart';

abstract interface class AdminDataSource {
  Future<AdminDashboardModel> fetchDashboard({
    required String schoolId,
    required DateTime date,
  });

  Stream<List<TodayAttendanceModel>> streamTodayAttendance({
    required String schoolId,
    required DateTime date,
  });

  Future<(List<AdminTeacherModel>, bool hasMore)> listTeachers({
    required String schoolId,
    required String? searchQuery,
    required String? cursor,
    required int limit,
  });

  Future<dynamic> getTeacherDetail({
    required String teacherId,
    required DateTime rangeStart,
    required DateTime rangeEnd,
  });

  Future<List<RecapItemModel>> fetchRecap({
    required String schoolId,
    required DateTime rangeStart,
    required DateTime rangeEnd,
  });

  Future<List<MonthlyStatModel>> fetchMonthlyStats({
    required String schoolId,
    required int year,
  });

  Future<int> broadcastAnnouncement({
    required String title,
    required String body,
  });

  Future<String> getSignedPhotoUrl({required String photoPath});
}
