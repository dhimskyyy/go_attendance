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
}
