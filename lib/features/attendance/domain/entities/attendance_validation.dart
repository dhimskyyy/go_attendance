/// Result of a server-side attendance validation (TDD §8.8, `validate-attendance`
/// Edge Function). Status derivation and geofence checks are authoritative.
class AttendanceValidation {
  const AttendanceValidation({
    required this.valid,
    required this.status,
    required this.isLate,
    required this.distanceM,
    required this.schoolTime,
    required this.timezone,
  });

  final bool valid;
  final String status;
  final bool isLate;
  final int distanceM;
  final String schoolTime;
  final String timezone;
}