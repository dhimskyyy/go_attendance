import 'package:flutter/material.dart';

import '../../../../core/constants/enums.dart';
import '../../domain/entities/notification_item.dart';

class NotificationListItem extends StatelessWidget {
  const NotificationListItem({
    required this.notification,
    required this.onTap,
    super.key,
  });

  final NotificationItem notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: notification.isRead
          ? null
          : Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.1),
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: _typeIcon(),
        title: Text(
          notification.title,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: notification.isRead
                ? FontWeight.normal
                : FontWeight.w600,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(
              notification.body,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 4),
            Text(
              _formatTime(notification.createdAt),
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
        trailing: notification.isRead
            ? null
            : Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary,
                  shape: BoxShape.circle,
                ),
              ),
      ),
    );
  }

  Widget _typeIcon() {
    return switch (notification.type) {
      NotificationType.attendanceSuccess => const Icon(
        Icons.check_circle,
        color: Colors.green,
      ),
      NotificationType.lateAttendance => const Icon(
        Icons.access_time,
        color: Colors.orange,
      ),
      NotificationType.outsideRadius => const Icon(
        Icons.location_off,
        color: Colors.red,
      ),
      NotificationType.checkoutReminder => const Icon(
        Icons.alarm,
        color: Colors.blue,
      ),
      NotificationType.autoCheckout => const Icon(
        Icons.bedtime,
        color: Colors.grey,
      ),
      NotificationType.systemAnnouncement => const Icon(
        Icons.campaign,
        color: Colors.purple,
      ),
    };
  }

  String _formatTime(DateTime time) {
    final now = DateTime.now();
    final diff = now.difference(time);

    if (diff.inMinutes < 60) {
      return '${diff.inMinutes} menit lalu';
    } else if (diff.inHours < 24) {
      return '${diff.inHours} jam lalu';
    } else if (diff.inDays < 7) {
      return '${diff.inDays} hari lalu';
    } else {
      return '${time.day}/${time.month}/${time.year}';
    }
  }
}
