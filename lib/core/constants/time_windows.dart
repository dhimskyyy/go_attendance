import 'package:flutter/material.dart';

/// Default attendance time windows mirrored from the DB schema.
///
/// Per-school overrides live in `schools.checkin_start` /
/// `schools.ontime_threshold` / `schools.checkout_start`; these constants are
/// the client-side mirrors used for UI gating and are validated server-side.
///
/// Check-in is a HARD window of [checkInStart]..[onTimeThreshold]: past the
/// threshold the RPC rejects with `TOO_LATE` and the scheduler auto-marks the
/// day as late (no check-in photo).
@immutable
class TimeWindows {
  const TimeWindows._();

  /// Earliest check-in (BR-1).
  static const TimeOfDay checkInStart = TimeOfDay(hour: 6, minute: 0);

  /// On-time threshold (BR-2): <= 07:15 → present, > 07:15 → late.
  static const TimeOfDay onTimeThreshold = TimeOfDay(hour: 7, minute: 15);

  /// Earliest check-out (BR-4).
  static const TimeOfDay checkOutStart = TimeOfDay(hour: 16, minute: 0);

  /// Reminder window begins.
  static const TimeOfDay reminderStart = TimeOfDay(hour: 20, minute: 0);

  /// Reminder window ends / auto check-out boundary (BR-8/BR-9).
  static const TimeOfDay autoCheckOutAt = TimeOfDay(hour: 4, minute: 0);

  /// Reminder cadence in minutes (BR-7).
  static const Duration reminderInterval = Duration(minutes: 15);
}
