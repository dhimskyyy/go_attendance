import 'package:intl/intl.dart';

/// Display formatters. Thin wrappers around `intl` so screens don't import
/// `intl` directly — easier to swap locales / mock in tests.
class Formatters {
  const Formatters._();

  static String shortDate(DateTime date) =>
      DateFormat('dd MMM yyyy').format(date);

  static String longDate(DateTime date) =>
      DateFormat('EEEE, dd MMMM yyyy').format(date);

  static String time(DateTime date) => DateFormat('HH:mm').format(date);

  static String dateTime(DateTime date) =>
      DateFormat('dd MMM yyyy • HH:mm').format(date);

  /// "9h 12m" — for working duration.
  static String workingDuration(int minutes) {
    if (minutes < 0) return '0m';
    final int h = minutes ~/ 60;
    final int m = minutes % 60;
    if (h == 0) return '${m}m';
    if (m == 0) return '${h}h';
    return '${h}h ${m}m';
  }

  /// Compact distance (e.g. "40 m", "1.2 km").
  static String distance(int meters) {
    if (meters < 1000) return '$meters m';
    final double km = meters / 1000.0;
    return '${km.toStringAsFixed(km < 10 ? 2 : 1)} km';
  }
}
