import 'package:intl/intl.dart';
import 'package:timezone/timezone.dart' as tz;

/// School-timezone-aware date helpers.
///
/// All attendance business rules (06:00 lower bound, 07:15 threshold, 16:00
/// check-out gate, 20:00 → 04:00 reminder window) are evaluated in the
/// **school's IANA timezone** ([IANA tz database]). Never trust the device
/// timezone.
class DateTimeUtils {
  const DateTimeUtils._();

  /// Get the current moment as a UTC [DateTime].
  static DateTime nowUtc() => DateTime.now().toUtc();

  /// Convert a UTC [DateTime] into the given [ianaTimezone].
  static tz.TZDateTime toSchoolTime(DateTime utc, String ianaTimezone) {
    final tz.Location loc = tz.getLocation(ianaTimezone);
    return tz.TZDateTime.from(utc.toUtc(), loc);
  }

  /// Today's attendance date in the school's timezone, formatted yyyy-MM-dd.
  static String todayDateKey(String ianaTimezone, {DateTime? now}) {
    final tz.TZDateTime t = toSchoolTime(now ?? DateTime.now(), ianaTimezone);
    return DateFormat('yyyy-MM-dd').format(t);
  }

  /// Returns the day key (yyyy-MM-dd) for a given UTC timestamp in the
  /// school's timezone.
  static String dateKey(DateTime utc, String ianaTimezone) {
    final tz.TZDateTime t = toSchoolTime(utc, ianaTimezone);
    return DateFormat('yyyy-MM-dd').format(t);
  }

  /// Pretty time string ("HH:mm") for a UTC instant in the school timezone.
  static String formatTime(DateTime utc, String ianaTimezone) {
    final tz.TZDateTime t = toSchoolTime(utc, ianaTimezone);
    return DateFormat('HH:mm').format(t);
  }

  /// Pretty date string ("EEE, dd MMM yyyy").
  static String formatDate(DateTime utc, String ianaTimezone) {
    final tz.TZDateTime t = toSchoolTime(utc, ianaTimezone);
    return DateFormat('EEE, dd MMM yyyy').format(t);
  }

  /// Convenience to extract the [TimeOfDay]-like hour/minute pair in the
  /// school timezone without depending on Flutter's material library here.
  static ({int hour, int minute}) schoolTimeOfDay(
    DateTime utc,
    String ianaTimezone,
  ) {
    final tz.TZDateTime t = toSchoolTime(utc, ianaTimezone);
    return (hour: t.hour, minute: t.minute);
  }

  /// Evaluates whether check-in is allowed in the school timezone: on or after
  /// [startHour]:[startMinute] and no later than [endHour]:[endMinute]. Past
  /// the on-time threshold (default 07:15) the check-in window is CLOSED and
  /// the day is marked late server-side (BR-1/BR-2).
  static bool isCheckInAllowed(
    DateTime utc,
    String ianaTimezone, {
    int startHour = 6,
    int startMinute = 0,
    int endHour = 7,
    int endMinute = 15,
  }) {
    final ({int hour, int minute}) tod = schoolTimeOfDay(utc, ianaTimezone);
    final int minutes = tod.hour * 60 + tod.minute;
    return minutes >= startHour * 60 + startMinute &&
        minutes <= endHour * 60 + endMinute;
  }

  /// Evaluates whether check-out is allowed (>= 16:00 in school timezone,
  /// unless [startHour] override). Mirrors DB gate `checkout_start` (BR-4).
  static bool isCheckOutAllowed(
    DateTime utc,
    String ianaTimezone, {
    int startHour = 16,
  }) {
    final ({int hour, int minute}) tod = schoolTimeOfDay(utc, ianaTimezone);
    final int minutes = tod.hour * 60 + tod.minute;
    return minutes >= startHour * 60;
  }

  /// Evaluates whether the check-in window has closed (> 07:15 in school
  /// timezone) — the server rejects with TOO_LATE past this point.
  static bool isCheckInLate(DateTime utc, String ianaTimezone) {
    final ({int hour, int minute}) tod = schoolTimeOfDay(utc, ianaTimezone);
    final int minutes = tod.hour * 60 + tod.minute;
    return minutes > (7 * 60 + 15);
  }
}

/// Lightweight value type so we don't pull `flutter/material.dart` into pure
/// domain code that only needs hour/minute.
class TimeOfDayValue implements Comparable<TimeOfDayValue> {
  const TimeOfDayValue(this.hour, this.minute);
  final int hour;
  final int minute;

  int get inMinutes => hour * 60 + minute;

  @override
  int compareTo(TimeOfDayValue other) => inMinutes.compareTo(other.inMinutes);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TimeOfDayValue && other.hour == hour && other.minute == minute;

  @override
  int get hashCode => Object.hash(hour, minute);

  @override
  String toString() =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
}
