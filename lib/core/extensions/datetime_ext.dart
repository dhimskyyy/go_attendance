import 'package:flutter/material.dart';

extension DateTimeX on DateTime {
  bool get isToday {
    final DateTime now = DateTime.now();
    return year == now.year && month == now.month && day == now.day;
  }

  /// Local time HH:mm.
  String get hhmm => '${hour.toString().padLeft(2, '0')}:'
      '${minute.toString().padLeft(2, '0')}';
}

extension TimeOfDayX on TimeOfDay {
  int get inMinutes => hour * 60 + minute;

  bool isBeforeOrEqual(TimeOfDay other) =>
      inMinutes <= other.inMinutes;

  bool isAfterOrEqual(TimeOfDay other) =>
      inMinutes >= other.inMinutes;
}
