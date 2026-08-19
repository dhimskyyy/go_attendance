import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../entities/notification_item.dart';

abstract interface class NotificationRepository {
  Stream<List<NotificationItem>> watchNotifications();

  Future<Either<Failure, List<NotificationItem>>> getNotifications({
    required int limit,
    required int offset,
  });

  Future<Either<Failure, int>> getUnreadCount();

  Future<Either<Failure, void>> markAsRead({required String notificationId});

  Future<Either<Failure, void>> markAllAsRead();

  Future<Either<Failure, void>> deleteNotification({
    required String notificationId,
  });
}
