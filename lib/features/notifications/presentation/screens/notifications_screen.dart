import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/extensions/enum_ext.dart';
import '../../../../core/routing/routes.dart';
import '../../../../core/utils/logger.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/error_retry.dart';
import '../../data/providers/notification_data_providers.dart';
import '../../domain/entities/notification_item.dart';
import '../providers/notifications_providers.dart';
import '../widgets/notification_list_item.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifications = ref.watch(notificationsNotifierProvider);
    final unreadCountAsync = ref.watch(unreadCountNotifierProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifikasi'),
        actions: [
          Consumer(
            builder: (context, ref, _) {
              final unread = unreadCountAsync.valueOrNull ?? 0;
              if (unread > 0) {
                return _buildMarkAllReadButton(context, ref);
              }
              return const SizedBox.shrink();
            },
          ),
        ],
      ),
      body: notifications.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => ErrorRetry(
          message: 'Gagal memuat notifikasi',
          onRetry: () async {
            ref.invalidate(notificationsNotifierProvider);
          },
        ),
        data: (items) {
          if (items.isEmpty) {
            return const EmptyState(
              icon: Icons.notifications_none_outlined,
              message: 'Tidak ada notifikasi.',
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final notification = items[index];
              return Dismissible(
                key: ValueKey(notification.id),
                direction: DismissDirection.endToStart,
                onDismissed: (_) => _handleDelete(context, ref, notification),
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 24),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.error,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.delete_outline,
                    color: Theme.of(context).colorScheme.onError,
                  ),
                ),
                child: NotificationListItem(
                  notification: notification,
                  onTap: () => _handleTap(context, ref, notification),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _handleTap(
    BuildContext context,
    WidgetRef ref,
    NotificationItem notification,
  ) async {
    if (!notification.isRead) {
      ref
          .read(notificationsNotifierProvider.notifier)
          .markReadLocally(notification.id);
      ref.read(unreadCountNotifierProvider.notifier).refresh();

      final result = await ref
          .read(markAsReadUseCaseProvider)(notificationId: notification.id);
      result.fold(
        (failure) => AppLogger.error(
          'notifications.mark_read',
          failure,
          StackTrace.current,
        ),
        (_) {},
      );
    }

    if (!context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) =>
          _NotificationDetailSheet(notification: notification),
    );
  }

  void _handleDelete(
    BuildContext context,
    WidgetRef ref,
    NotificationItem notification,
  ) {
    ref
        .read(notificationsNotifierProvider.notifier)
        .removeLocally(notification.id);
    ref.read(unreadCountNotifierProvider.notifier).refresh();

    ref
        .read(deleteNotificationUseCaseProvider)(notificationId: notification.id)
        .then((result) {
      result.fold(
        (failure) {
          AppLogger.error(
            'notifications.delete',
            failure,
            StackTrace.current,
          );
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Gagal menghapus notifikasi: ${failure.message}',
                ),
              ),
            );
          }
          ref.invalidate(notificationsNotifierProvider);
        },
        (_) {},
      );
    });
  }

  Widget _buildMarkAllReadButton(BuildContext context, WidgetRef ref) {
    return IconButton(
      onPressed: () async {
        final markAllUseCase = ref.read(markAllAsReadUseCaseProvider);
        final result = await markAllUseCase();

        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                result.fold(
                  (failure) => 'Gagal menandai semua dibaca',
                  (_) => 'Semua notifikasi ditandai dibaca',
                ),
              ),
            ),
          );
        }

        ref.read(unreadCountNotifierProvider.notifier).refresh();
      },
      icon: const Icon(Icons.mark_email_read_outlined),
      tooltip: 'Tandai semua dibaca',
    );
  }
}

class _NotificationDetailSheet extends StatelessWidget {
  const _NotificationDetailSheet({required this.notification});

  final NotificationItem notification;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool hasAttendance = notification.attendanceId != null;

    return Padding(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(notification.type.icon, color: colors.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  notification.type.label,
                  style: textTheme.titleSmall?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            notification.title,
            style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(notification.body, style: textTheme.bodyMedium),
          const SizedBox(height: 16),
          Text(
            _formatFullTime(notification.createdAt),
            style: textTheme.labelMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          if (hasAttendance) ...[
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () {
                  Navigator.of(context).pop();
                  context.push(
                    Routes.attendanceDetailFor(notification.attendanceId!),
                  );
                },
                icon: const Icon(Icons.receipt_long_outlined),
                label: const Text('Lihat Detail Absensi'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _formatFullTime(DateTime time) {
    final DateTime local = time.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(local.day)}/${two(local.month)}/${local.year} '
        '${two(local.hour)}:${two(local.minute)}';
  }
}