import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../../../core/config/app_constants.dart';
import '../../../../core/network/connectivity_service.dart';
import '../../../../services/supabase_service.dart';
import '../models/home_models.dart';

abstract interface class HomeDataSource {
  Future<SchoolModel> fetchSchool(String schoolId);
  Future<TodayAttendanceModel?> fetchTodayAttendance({
    required String teacherId,
    required DateTime date,
  });
  Future<List<TodayAttendanceModel>> fetchMonthlyAttendance({
    required String teacherId,
    required DateTime month,
  });
  Future<bool> isOnline();
  String cacheKey(String teacherId, DateTime date);
  String get todayBoxName;
}

/// Remote data source for school + today attendance + monthly summary.
class HomeRemoteDataSource implements HomeDataSource {
  HomeRemoteDataSource({
    required SupabaseService supabase,
    required ConnectivityService connectivity,
  }) : _supabase = supabase,
       _connectivity = connectivity;

  final SupabaseService _supabase;
  final ConnectivityService _connectivity;

  @override
  Future<SchoolModel> fetchSchool(String schoolId) async {
    final List<Map<String, dynamic>> rows = await _supabase
        .table('schools')
        .select()
        .eq('id', schoolId)
        .limit(1);
    if (rows.isEmpty) {
      throw sb.PostgrestException(
        message: 'School $schoolId not found.',
        code: 'PGRST116',
      );
    }
    return SchoolModel.fromJson(rows.first);
  }

  /// Returns today's attendance row, or null if the teacher has not checked
  /// in yet. The cast through [Map<String, dynamic>] is needed because the
  /// Postgrest client returns `dynamic`.
  @override
  Future<TodayAttendanceModel?> fetchTodayAttendance({
    required String teacherId,
    required DateTime date,
  }) async {
    final String dateStr =
        '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    final List<Map<String, dynamic>> rows = await _supabase
        .table('attendance')
        .select()
        .eq('teacher_id', teacherId)
        .eq('attendance_date', dateStr)
        .limit(1);
    if (rows.isEmpty) return null;
    return TodayAttendanceModel.fromJson(rows.first);
  }

  @override
  Future<List<TodayAttendanceModel>> fetchMonthlyAttendance({
    required String teacherId,
    required DateTime month,
  }) async {
    final DateTime first = DateTime(month.year, month.month, 1);
    final DateTime firstNext = DateTime(month.year, month.month + 1, 1);
    final String from =
        '${first.year.toString().padLeft(4, '0')}-${first.month.toString().padLeft(2, '0')}-${first.day.toString().padLeft(2, '0')}';
    final String to =
        '${firstNext.year.toString().padLeft(4, '0')}-${firstNext.month.toString().padLeft(2, '0')}-${firstNext.day.toString().padLeft(2, '0')}';
    final List<Map<String, dynamic>> rows = await _supabase
        .table('attendance')
        .select()
        .eq('teacher_id', teacherId)
        .gte('attendance_date', from)
        .lt('attendance_date', to);
    return rows.map(TodayAttendanceModel.fromJson).toList(growable: false);
  }

  /// Snapshot of `connectivityProvider` for the repository to decide whether
  /// to write-through. Wrapped to make stubbing easier in tests.
  @override
  Future<bool> isOnline() => _connectivity.isOnline();

  /// Cached write key per (teacher, date) for the today box.
  @override
  String cacheKey(String teacherId, DateTime date) =>
      '${teacherId}_${date.year}-${date.month}-${date.day}';

  @override
  String get todayBoxName => AppConstants.todayAttendanceBox;
}
