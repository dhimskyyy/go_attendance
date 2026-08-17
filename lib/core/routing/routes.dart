/// Route path constants. Screens never construct path strings ad hoc; they
/// use these constants and typed helpers.
class Routes {
  const Routes._();

  // Public
  static const String splash = '/splash';
  static const String login = '/login';
  static const String register = '/register';
  static const String forgot = '/forgot';
  static const String resetPassword = '/reset-password';

  // Teacher shell
  static const String home = '/home';
  static const String history = '/history';
  static const String notifications = '/notifications';
  static const String profile = '/profile';

  // Sub-flows
  static const String checkIn = '/checkin';
  static const String checkOut = '/checkout';
  static const String face = '/face';
  static const String profileEdit = '/profile/edit';
  static const String profilePassword = '/profile/password';
  static const String settings = '/settings';

  // Attendance detail (shared)
  static const String attendanceDetail = '/attendance/:id';

  // Admin shell
  static const String adminHome = '/admin';
  static const String adminToday = '/admin/today';
  static const String adminTeachers = '/admin/teachers';
  static const String adminTeacherDetail = '/admin/teacher/:id';
  static const String adminRecap = '/admin/recap';
  static const String adminStats = '/admin/stats';
  static const String adminProfile = '/admin/profile';

  // Helpers
  static String attendanceDetailFor(String id) => '/attendance/$id';
  static String adminTeacherDetailFor(String id) => '/admin/teacher/$id';
}
