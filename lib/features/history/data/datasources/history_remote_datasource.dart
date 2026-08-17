import '../../../../services/supabase_service.dart';
import '../models/attendance_history_model.dart';

abstract interface class HistoryDataSource {
  Future<List<AttendanceHistoryModel>> fetchHistory({
    required String teacherId,
    required DateTime rangeStart,
    required DateTime rangeEnd,
    required int limit,
    required int offset,
  });

  Future<AttendanceHistoryModel?> fetchAttendanceDetail({
    required String attendanceId,
  });

  Future<String> getSignedPhotoUrl({required String bucketPath});
}

class HistoryRemoteDataSource implements HistoryDataSource {
  HistoryRemoteDataSource({required SupabaseService supabase})
    : _supabase = supabase;

  final SupabaseService _supabase;

  @override
  Future<List<AttendanceHistoryModel>> fetchHistory({
    required String teacherId,
    required DateTime rangeStart,
    required DateTime rangeEnd,
    required int limit,
    required int offset,
  }) async {
    final String startDate =
        '${rangeStart.year}-${rangeStart.month.toString().padLeft(2, '0')}-${rangeStart.day.toString().padLeft(2, '0')}';
    final String endDate =
        '${rangeEnd.year}-${rangeEnd.month.toString().padLeft(2, '0')}-${rangeEnd.day.toString().padLeft(2, '0')}';

    final List<Map<String, dynamic>> rows = await _supabase
        .table('attendance')
        .select()
        .eq('teacher_id', teacherId)
        .gte('attendance_date', startDate)
        .lte('attendance_date', endDate)
        .order('attendance_date', ascending: false)
        .range(offset, offset + limit - 1);

    return rows.map(AttendanceHistoryModel.fromJson).toList();
  }

  @override
  Future<AttendanceHistoryModel?> fetchAttendanceDetail({
    required String attendanceId,
  }) async {
    Map<String, dynamic>? row = await _supabase
        .table('attendance')
        .select()
        .eq('id', attendanceId)
        .maybeSingle();

    // Admin same-school reads can be empty on public.attendance until
    // 0021_fix_attendance_admin_select is applied. The admin view joins
    // attendance + profiles and already works for dashboard / today.
    row ??= await _supabase
        .table('v_attendance_admin')
        .select()
        .eq('id', attendanceId)
        .maybeSingle();

    if (row == null) return null;
    return AttendanceHistoryModel.fromJson(row);
  }

  @override
  Future<String> getSignedPhotoUrl({required String bucketPath}) async {
    final uri = await _supabase.storage
        .from('attendance-photos')
        .createSignedUrl(bucketPath, 3600);
    return uri;
  }
}
