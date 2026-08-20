import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/enums.dart';
import '../../../../core/theme/colors.dart';
import '../../../../shared/widgets/status_chip.dart';
import '../../domain/entities/today_attendance.dart';

/// Today's attendance status card. Surfaces the four possible states:
///  - Not checked in yet (no row)
///  - Checked in (on time)
///  - Checked in (late)
///  - Checked out / auto check-out
class AttendanceCard extends ConsumerWidget {
  const AttendanceCard({required this.today, super.key});

  final TodayAttendance today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ({Color bg, Color fg, String title, String subtitle, IconData icon})
    spec = _specFor(today);

    return Card(
      elevation: 0,
      color: spec.bg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: <Widget>[
            Icon(spec.icon, color: spec.fg, size: 32),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    spec.title,
                    style: Theme.of(
                      context,
                    ).textTheme.titleMedium?.copyWith(color: spec.fg),
                  ),
                  if (spec.subtitle.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        spec.subtitle,
                        style: Theme.of(
                          context,
                        ).textTheme.bodyMedium?.copyWith(color: spec.fg),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            StatusChip(
              status: today.status,
              processingStatus: today.processingStatus,
            ),
          ],
        ),
      ),
    );
  }

  ({Color bg, Color fg, String title, String subtitle, IconData icon}) _specFor(
    TodayAttendance t,
  ) {
    if (!t.hasCheckedIn && t.status != AttendanceStatus.late) {
      return (
        bg: AppColors.surfaceDim,
        fg: AppColors.onSurfaceLight,
        title: 'Not checked in yet',
        subtitle: 'Tap check-in when you arrive at the school.',
        icon: Icons.event_busy_outlined,
      );
    }
    if (!t.hasCheckedIn && t.status == AttendanceStatus.late) {
      return (
        bg: AppColors.statusWarning.withValues(alpha: 0.12),
        fg: AppColors.statusWarning,
        title: 'Terlambat',
        subtitle: 'Tidak melakukan presensi masuk hari ini.',
        icon: Icons.access_time,
      );
    }
    switch (t.status) {
      case AttendanceStatus.present:
        return (
          bg: AppColors.statusValid.withValues(alpha: 0.10),
          fg: AppColors.statusValid,
          title: 'Checked in · On time',
          subtitle:
              'At ${_formatTime(t.checkInAt!)}${t.processingStatus == ProcessingStatus.failedLocation ? " · outside radius" : ""}',
          icon: Icons.check_circle_outline,
        );
      case AttendanceStatus.late:
        return (
          bg: AppColors.statusWarning.withValues(alpha: 0.12),
          fg: AppColors.statusWarning,
          title: 'Checked in · Late',
          subtitle:
              'At ${_formatTime(t.checkInAt!)}${t.processingStatus == ProcessingStatus.failedLocation ? " · outside radius" : ""}',
          icon: Icons.access_time,
        );
      case AttendanceStatus.checkedOut:
        return (
          bg: AppColors.statusInfo.withValues(alpha: 0.10),
          fg: AppColors.statusInfo,
          title: 'Checked out',
          subtitle: t.checkOutAt == null
              ? ''
              : 'At ${_formatTime(t.checkOutAt!)}',
          icon: Icons.logout,
        );
      case AttendanceStatus.autoCheckout:
        return (
          bg: AppColors.statusNeutral.withValues(alpha: 0.15),
          fg: AppColors.statusNeutral,
          title: 'Auto check-out',
          subtitle: 'Recorded by scheduler at 04:00 next day.',
          icon: Icons.bedtime_outlined,
        );
    }
  }

  String _formatTime(DateTime dt) {
    final local = dt.toLocal();
    final h = local.hour.toString().padLeft(2, '0');
    final m = local.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }
}
