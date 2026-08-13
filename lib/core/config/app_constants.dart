import 'package:flutter/material.dart';

/// Supabase configuration constants. Kept separate from [Env] so callers don't
/// accidentally log secrets when logging configuration state.
@immutable
class SupabaseConfig {
  const SupabaseConfig._();

  /// Storage bucket for attendance face photos. Path convention enforced by
  /// storage RLS: `{teacher_id}/{attendance_date}/{checkin|checkout}.jpg`.
  static const String attendancePhotosBucket = 'attendance-photos';

  /// Storage bucket for profile avatars. Path convention: `{user_id}/avatar.jpg`.
  static const String avatarsBucket = 'avatars';

  /// Realtime channel name for a user's notifications.
  static String notificationsChannel(String userId) => 'notifications:$userId';

  /// Realtime channel name for an admin's today attendance feed.
  static String todayAttendanceChannel(String schoolId, DateTime date) =>
      'attendance:school:$schoolId:date:${_formatDate(date)}';

  static String _formatDate(DateTime date) {
    final String y = date.year.toString().padLeft(4, '0');
    final String m = date.month.toString().padLeft(2, '0');
    final String d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }
}

/// Application-wide static constants (key names, magic strings).
@immutable
class AppConstants {
  const AppConstants._();

  /// Hive box names. Opening them happens in `bootstrap()`.
  static const String todayAttendanceBox = 'today_attendance';
  static const String profileBox = 'profile';
  static const String settingsBox = 'settings';
  static const String historyBox = 'history';

  /// `flutter_secure_storage` keys for token mirroring.
  static const String secureRefreshTokenKey = 'supabase_refresh_token';
  static const String secureAccessTokenKey = 'supabase_access_token';

  /// Cache TTLs (advisory; actual cache invalidation is event-driven).
  static const Duration todayStatusTtl = Duration(minutes: 5);
  static const Duration profileTtl = Duration(minutes: 30);
  static const Duration historyPageTtl = Duration(minutes: 2);

  /// UI timeouts.
  static const Duration splashTimeout = Duration(seconds: 3);
  static const Duration faceCaptureTimeout = Duration(seconds: 20);
  static const Duration photoUploadTimeout = Duration(seconds: 15);

  /// Default Hive key for the cached "today" row (single key).
  static const String todayAttendanceKey = 'today';

  /// Sentinel log tag for boundary telemetry.
  static const String logTag = 'go_attendance';
}

/// Default colour seed for [ThemeData] before the design system lands.
@Deprecated('Use AppTheme tokens once the design system is wired in.')
const Color kSeedColor = Color(0xFF1F6FEB);
