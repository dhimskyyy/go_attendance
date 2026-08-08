/// Mirror of `attendance.status` and related enums in Dart.
///
/// The Postgres CHECK constraints are the authoritative source; the Dart
/// values intentionally match the wire strings so round-trips are trivial.
enum AttendanceStatus {
  present('present'),
  late('late'),
  checkedOut('checked_out'),
  autoCheckout('auto_checkout');

  const AttendanceStatus(this.wire);
  final String wire;

  static AttendanceStatus fromWire(String value) {
    for (final AttendanceStatus s in AttendanceStatus.values) {
      if (s.wire == value) return s;
    }
    throw ArgumentError('Unknown attendance status: $value');
  }
}

enum ProcessingStatus {
  valid('valid'),
  failedLocation('failed_location');

  const ProcessingStatus(this.wire);
  final String wire;

  static ProcessingStatus fromWire(String value) {
    for (final ProcessingStatus s in ProcessingStatus.values) {
      if (s.wire == value) return s;
    }
    throw ArgumentError('Unknown processing status: $value');
  }
}

enum UserRole {
  teacher('teacher'),
  admin('admin');

  const UserRole(this.wire);
  final String wire;

  static UserRole fromWire(String value) {
    for (final UserRole r in UserRole.values) {
      if (r.wire == value) return r;
    }
    throw ArgumentError('Unknown role: $value');
  }
}

enum NotificationType {
  attendanceSuccess('attendance_success'),
  lateAttendance('late_attendance'),
  outsideRadius('outside_radius'),
  checkoutReminder('checkout_reminder'),
  autoCheckout('auto_checkout'),
  systemAnnouncement('system_announcement');

  const NotificationType(this.wire);
  final String wire;

  static NotificationType fromWire(String value) {
    for (final NotificationType t in NotificationType.values) {
      if (t.wire == value) return t;
    }
    throw ArgumentError('Unknown notification type: $value');
  }
}

enum LeaveType {
  sick('sick'),
  permission('permission'),
  other('other');

  const LeaveType(this.wire);
  final String wire;

  static LeaveType fromWire(String value) {
    for (final LeaveType t in LeaveType.values) {
      if (t.wire == value) return t;
    }
    throw ArgumentError('Unknown leave type: $value');
  }
}

enum LeaveStatus {
  pending('pending'),
  approved('approved'),
  rejected('rejected');

  const LeaveStatus(this.wire);
  final String wire;

  static LeaveStatus fromWire(String value) {
    for (final LeaveStatus s in LeaveStatus.values) {
      if (s.wire == value) return s;
    }
    throw ArgumentError('Unknown leave status: $value');
  }
}
