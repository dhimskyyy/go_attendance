import 'package:flutter/material.dart';

import '../../../../core/constants/enums.dart';
import '../../../../core/extensions/enum_ext.dart';
import '../../domain/entities/attendance_history_item.dart';

class HistoryListItem extends StatelessWidget {
  const HistoryListItem({required this.item, required this.onTap, super.key});

  final AttendanceHistoryItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        leading: _statusIcon(),
        title: Text(
          _formatDate(item.date),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        subtitle: _buildSubtitle(context),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }

  Widget _buildSubtitle(BuildContext context) {
    final checkInTime = item.checkInAt != null
        ? '${item.checkInAt!.hour.toString().padLeft(2, '0')}:${item.checkInAt!.minute.toString().padLeft(2, '0')}'
        : '-';

    final checkOutTime = item.checkOutAt != null
        ? '${item.checkOutAt!.hour.toString().padLeft(2, '0')}:${item.checkOutAt!.minute.toString().padLeft(2, '0')}'
        : '-';

    final duration = item.workingDurationMin != null
        ? '${(item.workingDurationMin! / 60).floor()}h ${item.workingDurationMin! % 60}m'
        : '-';

    return Text(
      'Masuk: $checkInTime | Pulang: $checkOutTime | Durasi: $duration',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.bodySmall,
    );
  }

  Widget _statusIcon() {
    return switch (item.status) {
      AttendanceStatus.present => const Icon(
        Icons.check_circle,
        color: Colors.green,
      ),
      AttendanceStatus.late => const Icon(
        Icons.access_time,
        color: Colors.orange,
      ),
      AttendanceStatus.checkedOut => const Icon(
        Icons.logout,
        color: Colors.blue,
      ),
      AttendanceStatus.autoCheckout => const Icon(
        Icons.bedtime_outlined,
        color: Colors.grey,
      ),
    };
  }

  String _formatDate(DateTime date) {
    final months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }
}
