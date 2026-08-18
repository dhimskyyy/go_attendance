import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../../../services/supabase_service.dart';
import '../models/attendance_model.dart';

abstract interface class AttendanceDataSource {
  Future<AttendanceModel> submitCheckIn({
    required double lat,
    required double lng,
    required int distance,
    required String photoUrl,
  });

  Future<AttendanceModel> submitCheckOut({
    required String attendanceId,
    required double lat,
    required double lng,
    required String photoUrl,
  });

  Future<Map<String, dynamic>> validateAttendance({
    required double lat,
    required double lng,
    required int distanceM,
    required DateTime checkInAt,
    required String teacherId,
  });
}

class AttendanceRemoteDataSource implements AttendanceDataSource {
  AttendanceRemoteDataSource({required SupabaseService supabase})
    : _supabase = supabase;

  final SupabaseService _supabase;

  @override
  Future<AttendanceModel> submitCheckIn({
    required double lat,
    required double lng,
    required int distance,
    required String photoUrl,
  }) async {
    final response = await _supabase.rpc(
      'rpc_submit_check_in',
      params: <String, dynamic>{
        'p_lat': lat,
        'p_lng': lng,
        'p_distance': distance,
        'p_photo_url': photoUrl,
      },
    );
    // Supabase RPC returns a map for single row responses
    return AttendanceModel.fromJson(response as Map<String, dynamic>);
  }

  @override
  Future<AttendanceModel> submitCheckOut({
    required String attendanceId,
    required double lat,
    required double lng,
    required String photoUrl,
  }) async {
    final response = await _supabase.rpc(
      'rpc_submit_check_out',
      params: <String, dynamic>{
        'p_attendance_id': attendanceId,
        'p_lat': lat,
        'p_lng': lng,
        'p_photo_url': photoUrl,
      },
    );
    return AttendanceModel.fromJson(response as Map<String, dynamic>);
  }

  @override
  Future<Map<String, dynamic>> validateAttendance({
    required double lat,
    required double lng,
    required int distanceM,
    required DateTime checkInAt,
    required String teacherId,
  }) async {
    final response = await _supabase.invokeEdgeFunction(
      'validate-attendance',
      body: <String, dynamic>{
        'lat': lat,
        'lng': lng,
        'distance_m': distanceM,
        'check_in_at': checkInAt.toUtc().toIso8601String(),
        'teacher_id': teacherId,
      },
    );

    final Map<String, dynamic> data = response.data is Map<String, dynamic>
        ? response.data as Map<String, dynamic>
        : <String, dynamic>{};

    if (response.status < 200 || response.status >= 300) {
      throw sb.FunctionsHttpException(
        status: response.status,
        details: data['error'] ?? 'Validation failed',
      );
    }
    final Object? error = data['error'];
    if (error != null) {
      throw sb.FunctionsHttpException(status: 400, details: error);
    }
    return data;
  }
}
