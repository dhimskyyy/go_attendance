import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../entities/notification_item.dart';
import '../repositories/notification_repository.dart';

class GetNotifications {
  const GetNotifications(this._repository);
  final NotificationRepository _repository;

  Future<Either<Failure, List<NotificationItem>>> call({
    int limit = 50,
    int offset = 0,
  }) async => _repository.getNotifications(limit: limit, offset: offset);
}

class MarkAsRead {
  const MarkAsRead(this._repository);
  final NotificationRepository _repository;

  Future<Either<Failure, void>> call({required String notificationId}) async =>
      _repository.markAsRead(notificationId: notificationId);
}

class MarkAllAsRead {
  const MarkAllAsRead(this._repository);
  final NotificationRepository _repository;

  Future<Either<Failure, void>> call() async => _repository.markAllAsRead();
}

class GetUnreadCount {
  const GetUnreadCount(this._repository);
  final NotificationRepository _repository;

  Future<Either<Failure, int>> call() async => _repository.getUnreadCount();
}

class DeleteNotification {
  const DeleteNotification(this._repository);
  final NotificationRepository _repository;

  Future<Either<Failure, void>> call({required String notificationId}) async =>
      _repository.deleteNotification(notificationId: notificationId);
}
