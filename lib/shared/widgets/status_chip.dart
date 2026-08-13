import 'package:flutter/material.dart';

import '../../core/constants/enums.dart';
import '../../core/extensions/enum_ext.dart';
import '../../core/theme/colors.dart';

class StatusChip extends StatelessWidget {
  const StatusChip({required this.status, this.processingStatus, super.key});

  final AttendanceStatus status;
  final ProcessingStatus? processingStatus;

  @override
  Widget build(BuildContext context) {
    final ({Color bg, Color fg}) palette = _palette();
    final String label = processingStatus == ProcessingStatus.failedLocation
        ? '${status.label} · Outside radius'
        : status.label;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: palette.bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(
          context,
        ).textTheme.labelMedium?.copyWith(color: palette.fg),
      ),
    );
  }

  ({Color bg, Color fg}) _palette() {
    if (processingStatus == ProcessingStatus.failedLocation) {
      return (
        bg: AppColors.statusError.withValues(alpha: 0.12),
        fg: AppColors.statusError,
      );
    }
    switch (status) {
      case AttendanceStatus.present:
        return (
          bg: AppColors.statusValid.withValues(alpha: 0.12),
          fg: AppColors.statusValid,
        );
      case AttendanceStatus.late:
        return (
          bg: AppColors.statusWarning.withValues(alpha: 0.12),
          fg: AppColors.statusWarning,
        );
      case AttendanceStatus.checkedOut:
        return (
          bg: AppColors.statusInfo.withValues(alpha: 0.12),
          fg: AppColors.statusInfo,
        );
      case AttendanceStatus.autoCheckout:
        return (
          bg: AppColors.statusNeutral.withValues(alpha: 0.18),
          fg: AppColors.statusNeutral,
        );
    }
  }
}
