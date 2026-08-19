import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/logger.dart';
import '../../data/providers/notification_data_providers.dart';
import '../../domain/entities/notification_item.dart';
import '../../domain/usecases/notification_usecases.dart';

final _notificationsStreamProvider = StreamProvider<List<NotificationItem>>((
  ref,
) {
  return ref.watch(notificationRepositoryProvider).watchNotifications();
});

class NotificationsNotifier extends StreamNotifier<List<NotificationItem>> {
  @override
  Stream<List<NotificationItem>> build() {
    ref.listen(_notificationsStreamProvider, (_, __) {}, fireImmediately: true);
    return ref.watch(notificationRepositoryProvider).watchNotifications();
  }

  void markReadLocally(String notificationId) {
    final List<NotificationItem>? current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(
      current
          .map(
            (n) => n.id == notificationId ? n.copyWith(isRead: true) : n,
          )
          .toList(),
    );
  }

  void removeLocally(String notificationId) {
    final List<NotificationItem>? current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(
      current.where((n) => n.id != notificationId).toList(),
    );
  }
}

class UnreadCountNotifier extends AutoDisposeAsyncNotifier<int> {
  @override
  Future<int> build() async {
    ref.listen<AsyncValue<List<NotificationItem>>>(
      _notificationsStreamProvider,
      (_, __) {
        refresh();
      },
      fireImmediately: false,
    );

    final GetUnreadCount useCase = GetUnreadCount(
      ref.watch(notificationRepositoryProvider),
    );
    final result = await useCase();

    return result.fold((failure) {
      AppLogger.error(
        'notifications.unread_count',
        failure,
        StackTrace.current,
      );
      return 0;
    }, (count) => count);
  }

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(build);
  }
}

final notificationsNotifierProvider =
    StreamNotifierProvider<NotificationsNotifier, List<NotificationItem>>(
      NotificationsNotifier.new,
    );

final unreadCountNotifierProvider =
    AutoDisposeAsyncNotifierProvider<UnreadCountNotifier, int>(
      UnreadCountNotifier.new,
    );
