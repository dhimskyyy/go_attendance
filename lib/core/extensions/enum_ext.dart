import 'package:flutter/material.dart';

import '../constants/enums.dart';

extension AttendanceStatusX on AttendanceStatus {
  String get label {
    switch (this) {
      case AttendanceStatus.present:
        return 'Present';
      case AttendanceStatus.late:
        return 'Late';
      case AttendanceStatus.checkedOut:
        return 'Checked out';
      case AttendanceStatus.autoCheckout:
        return 'Auto check-out';
    }
  }
}

extension ProcessingStatusX on ProcessingStatus {
  String get label {
    switch (this) {
      case ProcessingStatus.valid:
        return 'Valid';
      case ProcessingStatus.failedLocation:
        return 'Outside radius';
    }
  }
}

extension UserRoleX on UserRole {
  String get label {
    switch (this) {
      case UserRole.teacher:
        return 'Teacher';
      case UserRole.admin:
        return 'Admin';
    }
  }
}

extension NotificationTypeX on NotificationType {
  String get label {
    switch (this) {
      case NotificationType.attendanceSuccess:
        return 'Check-in success';
      case NotificationType.lateAttendance:
        return 'Late check-in';
      case NotificationType.outsideRadius:
        return 'Outside school area';
      case NotificationType.checkoutReminder:
        return 'Check-out reminder';
      case NotificationType.autoCheckout:
        return 'Auto check-out';
      case NotificationType.systemAnnouncement:
        return 'System announcement';
    }
  }

  IconData get icon {
    switch (this) {
      case NotificationType.attendanceSuccess:
        return Icons.check_circle_outline;
      case NotificationType.lateAttendance:
        return Icons.access_time;
      case NotificationType.outsideRadius:
        return Icons.location_off_outlined;
      case NotificationType.checkoutReminder:
        return Icons.notifications_active_outlined;
      case NotificationType.autoCheckout:
        return Icons.bedtime_outlined;
      case NotificationType.systemAnnouncement:
        return Icons.campaign_outlined;
    }
  }
}
