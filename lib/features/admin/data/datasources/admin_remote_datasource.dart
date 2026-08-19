import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../../../services/supabase_service.dart';
import '../../domain/entities/admin_dashboard.dart';
import '../models/admin_dashboard_model.dart';
import '../models/admin_teacher_model.dart';
import '../models/monthly_stat_model.dart';
import '../models/recap_item_model.dart';
import '../models/recent_checkin_model.dart';
import '../models/today_attendance_model.dart';
import 'admin_data_source.dart';

String _formatDate(DateTime d) {
  final String y = d.year.toString().padLeft(4, '0');
  final String m = d.month.toString().padLeft(2, '0');
  final String day = d.day.toString().padLeft(2, '0');
  return '$y-$m-$day';
}

int _workdaysInMonth(int year, int month) {
  final int days = DateTime(year, month + 1, 0).day;
  int workdays = 0;
  for (int d = 1; d <= days; d++) {
    final int weekday = DateTime(year, month, d).weekday;
    if (weekday != DateTime.saturday && weekday != DateTime.sunday) {
      workdays += 1;
    }
  }
  return workdays;
}

class AdminRemoteDataSource implements AdminDataSource {
  AdminRemoteDataSource({required SupabaseService supabase})
    : _supabase = supabase;

  final SupabaseService _supabase;

  @override
  Future<AdminDashboardModel> fetchDashboard({
    required String schoolId,
    required DateTime date,
  }) async {
    final String dateStr = _formatDate(date);

    // Aggregate counts from the admin view (attendance + profile join).
    final List<Map<String, dynamic>> rows = await _supabase
        .table('v_attendance_admin')
        .select(
          'id, status, is_late, processing_status, check_in_at, distance_m, full_name, nip',
        )
        .eq('school_id', schoolId)
        .eq('attendance_date', dateStr)
        .order('check_in_at', ascending: false);

    final List<Map<String, dynamic>> teacherRows = await _supabase
        .table('profiles')
        .select('id')
        .eq('school_id', schoolId)
        .eq('role', 'teacher')
        .eq('is_active', true);

    int present = 0;
    int late = 0;
    int auto = 0;
    final List<RecentCheckIn> recent = [];

    for (final Map<String, dynamic> row in rows) {
      final String status = (row['status'] as String?) ?? 'present';
      final bool isLate = (row['is_late'] as bool?) ?? false;
      final String proc = (row['processing_status'] as String?) ?? 'valid';

      // Only count present/late as "attendance", not failed_location.
      if (proc == 'failed_location') continue;

      if (status == 'present') present += 1;
      if (status == 'late' || isLate) late += 1;
      if (status == 'auto_checkout') auto += 1;

      if (recent.length < 5 && row['check_in_at'] != null) {
        recent.add(
          RecentCheckInModel(
            attendanceId: row['id'] as String,
            teacherName: row['full_name'] as String? ?? 'Unknown',
            teacherNip: row['nip'] as String?,
            status: status,
            checkInAt: DateTime.parse(row['check_in_at'] as String),
            distanceM: row['distance_m'] as int?,
          ).toEntity(),
        );
      }
    }

    final int totalTeachers = teacherRows.length;
    final int recorded = present + late + auto;
    final int absent = (totalTeachers - recorded).clamp(0, totalTeachers);

    return AdminDashboardModel(
      totalTeachers: totalTeachers,
      presentToday: present,
      lateToday: late,
      absentToday: absent,
      autoCheckoutToday: auto,
      recentCheckIns: recent,
    );
  }

  @override
  Stream<List<TodayAttendanceModel>> streamTodayAttendance({
    required String schoolId,
    required DateTime date,
  }) async* {
    final String dateStr = _formatDate(date);
    final String channelName = 'attendance:school:$schoolId:date:$dateStr';

    yield await _fetchToday(schoolId: schoolId, dateStr: dateStr);

    final controller = StreamController<List<TodayAttendanceModel>>.broadcast();
    final sb.RealtimeChannel channel = _supabase.channel(channelName);

    void trigger() async {
      try {
        final next = await _fetchToday(schoolId: schoolId, dateStr: dateStr);
        if (!controller.isClosed) controller.add(next);
      } catch (e) {
        if (!controller.isClosed) controller.addError(e);
      }
    }

    channel
        .onPostgresChanges(
          event: sb.PostgresChangeEvent.all,
          schema: 'public',
          table: 'attendance',
          callback: (sb.PostgresChangePayload payload) => trigger(),
        )
        .subscribe();

    controller.onCancel = () async {
      await _supabase.client.removeChannel(channel);
    };

    yield* controller.stream;
  }

  Future<List<TodayAttendanceModel>> _fetchToday({
    required String schoolId,
    required String dateStr,
  }) async {
    final List<Map<String, dynamic>> rows = await _supabase
        .table('v_attendance_admin')
        .select()
        .eq('school_id', schoolId)
        .eq('attendance_date', dateStr)
        .order('check_in_at', ascending: false);

    return rows.map(TodayAttendanceModel.fromJson).toList();
  }

  @override
  Future<(List<AdminTeacherModel>, bool hasMore)> listTeachers({
    required String schoolId,
    required String? searchQuery,
    required String? cursor,
    required int limit,
  }) async {
    final int offset = cursor != null ? int.tryParse(cursor) ?? 0 : 0;

    var query = _supabase
        .table('profiles')
        .select()
        .eq('school_id', schoolId)
        .eq('role', 'teacher');

    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      final String term = searchQuery.trim();
      query = query.or('full_name.ilike.%$term%,nip.ilike.%$term%');
    }

    final List<Map<String, dynamic>> rows = await query
        .order('full_name', ascending: true)
        .range(offset, offset + limit);

    final bool hasMore = rows.length > limit;
    final List<Map<String, dynamic>> items = hasMore
        ? rows.sublist(0, limit)
        : rows;

    final teachers = items.map(AdminTeacherModel.fromJson).toList();
    return (teachers, hasMore);
  }

  @override
  Future<dynamic> getTeacherDetail({
    required String teacherId,
    required DateTime rangeStart,
    required DateTime rangeEnd,
  }) async {
    final List<Map<String, dynamic>> rows = await _supabase
        .table('v_attendance_admin')
        .select()
        .eq('teacher_id', teacherId)
        .gte('attendance_date', _formatDate(rangeStart))
        .lte('attendance_date', _formatDate(rangeEnd))
        .order('attendance_date', ascending: false);

    final List<Map<String, dynamic>> profileRows = await _supabase
        .table('profiles')
        .select()
        .eq('id', teacherId);

    return <String, dynamic>{
      'records': rows,
      'profile': profileRows.isEmpty ? null : profileRows.first,
    };
  }

  @override
  Future<List<RecapItemModel>> fetchRecap({
    required String schoolId,
    required DateTime rangeStart,
    required DateTime rangeEnd,
  }) async {
    final int days = rangeEnd.difference(rangeStart).inDays + 1;

    final List<Map<String, dynamic>> teacherRows = await _supabase
        .table('profiles')
        .select('id, full_name, nip')
        .eq('school_id', schoolId)
        .eq('role', 'teacher');

    final List<Map<String, dynamic>> attendanceRows = await _supabase
        .table('attendance')
        .select('teacher_id, status, is_late')
        .eq('school_id', schoolId)
        .gte('attendance_date', _formatDate(rangeStart))
        .lte('attendance_date', _formatDate(rangeEnd));

    final List<Map<String, dynamic>> autoRows = await _supabase
        .table('attendance')
        .select('teacher_id')
        .eq('school_id', schoolId)
        .eq('status', 'auto_checkout')
        .gte('attendance_date', _formatDate(rangeStart))
        .lte('attendance_date', _formatDate(rangeEnd));

    final Map<String, _Tally> tally = <String, _Tally>{};
    for (final Map<String, dynamic> row in teacherRows) {
      final String id = row['id'] as String;
      tally[id] = _Tally(
        teacherId: id,
        teacherName: row['full_name'] as String? ?? 'Unknown',
        teacherNip: row['nip'] as String?,
      );
    }

    for (final Map<String, dynamic> row in attendanceRows) {
      final String id = row['teacher_id'] as String;
      final _Tally? t = tally[id];
      if (t == null) continue;
      final String status = (row['status'] as String?) ?? 'present';
      final bool isLate = (row['is_late'] as bool?) ?? false;
      if (status == 'present') t.present += 1;
      if (status == 'late' || (isLate && status == 'present')) t.late += 1;
    }

    for (final Map<String, dynamic> row in autoRows) {
      final String id = row['teacher_id'] as String;
      final _Tally? t = tally[id];
      if (t != null) t.autoCheckout += 1;
    }

    final List<RecapItemModel> items = [];
    for (final _Tally t in tally.values) {
      final int recorded = t.present + t.late + t.autoCheckout;
      final int absent = (days - recorded).clamp(0, days);
      items.add(
        RecapItemModel(
          teacherId: t.teacherId,
          teacherName: t.teacherName,
          teacherNip: t.teacherNip,
          present: t.present,
          late: t.late,
          autoCheckout: t.autoCheckout,
          absent: absent,
        ),
      );
    }

    return items;
  }

  @override
  Future<List<MonthlyStatModel>> fetchMonthlyStats({
    required String schoolId,
    required int year,
  }) async {
    final String start = '$year-01-01';
    final String end = '$year-12-31';

    // Compute monthly stats on the fly from `attendance` (TDD §7.8: MVP can
    // compute instead of relying on a pg_cron-refreshed materialized view).
    final List<Map<String, dynamic>> rows = await _supabase
        .table('attendance')
        .select('status, is_late, processing_status')
        .eq('school_id', schoolId)
        .gte('attendance_date', start)
        .lte('attendance_date', end);

    final List<Map<String, dynamic>> teacherRows = await _supabase
        .table('profiles')
        .select('id')
        .eq('school_id', schoolId)
        .eq('role', 'teacher')
        .eq('is_active', true);

    final int teacherCount = teacherRows.length;

    final Map<String, _MStat> byMonth = <String, _MStat>{};
    for (int m = 1; m <= 12; m++) {
      final String key = '$year-${m.toString().padLeft(2, '0')}-01';
      byMonth[key] = _MStat(
        month: DateTime.parse(key),
        workdays: _workdaysInMonth(year, m),
      );
    }

    for (final Map<String, dynamic> row in rows) {
      final String date = row['attendance_date'] as String? ?? '';
      if (date.length < 7) continue;
      final String month = '${date.substring(0, 7)}-01';
      final _MStat? s = byMonth[month];
      if (s == null) continue;

      final String status = (row['status'] as String?) ?? 'present';
      final bool isLate = (row['is_late'] as bool?) ?? false;
      final String proc = (row['processing_status'] as String?) ?? 'valid';
      if (proc == 'failed_location') continue;

      if (status == 'present' && !isLate) s.present += 1;
      if (status == 'late' || (status == 'present' && isLate)) s.late += 1;
      if (status == 'auto_checkout') s.autoCheckout += 1;
    }

    return byMonth.values
        .map((s) {
          final int recorded = s.present + s.late + s.autoCheckout;
          final int absent = (teacherCount * s.workdays - recorded).clamp(
            0,
            teacherCount * s.workdays,
          );
          return MonthlyStatModel(
            month: s.month,
            present: s.present,
            late: s.late,
            autoCheckout: s.autoCheckout,
            absent: absent,
          );
        })
        .toList();
  }

  @override
  Future<int> broadcastAnnouncement({
    required String title,
    required String body,
  }) async {
    final sb.FunctionResponse response = await _supabase.invokeEdgeFunction(
      'broadcast-announcement',
      body: <String, String>{'title': title, 'body': body},
    );

    final Map<String, dynamic> data =
        response.data is Map<String, dynamic>
        ? response.data as Map<String, dynamic>
        : <String, dynamic>{};

    if (response.status < 200 || response.status >= 300) {
      throw sb.FunctionsHttpException(
        status: response.status,
        details: data['error'] ?? 'Broadcast failed',
      );
    }
    final Object? error = data['error'];
    if (error != null) {
      throw sb.FunctionsHttpException(status: 400, details: error);
    }

    return (data['sent'] as int?) ?? 0;
  }

  @override
  Future<String> getSignedPhotoUrl({required String photoPath}) async {
    final sb.FunctionResponse response = await _supabase.invokeEdgeFunction(
      'sign-photo-url',
      body: <String, String>{'path': photoPath},
    );

    final Map<String, dynamic> data =
        response.data is Map<String, dynamic>
        ? response.data as Map<String, dynamic>
        : <String, dynamic>{};

    if (response.status < 200 || response.status >= 300) {
      throw sb.FunctionsHttpException(
        status: response.status,
        details: data['error'] ?? 'Sign photo url failed',
      );
    }
    final Object? error = data['error'];
    if (error != null) {
      throw sb.FunctionsHttpException(status: 400, details: error);
    }

    final String? url = data['signedUrl'] as String?;
    if (url == null) {
      throw sb.FunctionsHttpException(
        status: 404,
        details: 'No signed url returned',
      );
    }
    return url;
  }
}

class _Tally {
  _Tally({
    required this.teacherId,
    required this.teacherName,
    required this.teacherNip,
  });

  final String teacherId;
  final String teacherName;
  final String? teacherNip;
  int present = 0;
  int late = 0;
  int autoCheckout = 0;
}

class _MStat {
  _MStat({required this.month, int? workdays}) : workdays = workdays ?? 0;

  final DateTime month;
  final int workdays;
  int present = 0;
  int late = 0;
  int autoCheckout = 0;
}
