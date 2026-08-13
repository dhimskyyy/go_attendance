import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/enums.dart';
import '../../../../core/routing/routes.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/error_retry.dart';
import '../../data/providers/notification_data_providers.dart';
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
              return NotificationListItem(
                notification: notification,
                onTap: () {
                  switch (notification.type) {
                    case NotificationType.checkoutReminder:
                      context.push(Routes.checkOut);
                    case NotificationType.autoCheckout:
                    case NotificationType.attendanceSuccess:
                    case NotificationType.lateAttendance:
                    case NotificationType.outsideRadius:
                      if (notification.attendanceId != null) {
                        context.push(
                          Routes.attendanceDetailFor(
                            notification.attendanceId!,
                          ),
                        );
                      }
                    case NotificationType.systemAnnouncement:
                      break;
                  }
                },
              );
            },
          );
        },
      ),
    );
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
