import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/logger.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/providers/notification_data_providers.dart';
import '../../domain/entities/notification_item.dart';
import '../../domain/repositories/notification_repository.dart';
import '../../domain/usecases/notification_usecases.dart';

class NotificationsNotifier extends StreamNotifier<List<NotificationItem>> {
  @override
  Stream<List<NotificationItem>> build() {
    return ref.watch(notificationRepositoryProvider).watchNotifications();
  }
}

class UnreadCountNotifier extends AutoDisposeAsyncNotifier<int> {
  @override
  Future<int> build() async {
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
