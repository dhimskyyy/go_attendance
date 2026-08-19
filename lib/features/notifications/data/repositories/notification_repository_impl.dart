import 'package:dartz/dartz.dart';

import '../../../../core/error/error_mapper.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/utils/logger.dart';
import '../../domain/entities/notification_item.dart';
import '../../domain/repositories/notification_repository.dart';
import '../datasources/notification_remote_datasource.dart';
import '../models/notification_model.dart';

class NotificationRepositoryImpl implements NotificationRepository {
  NotificationRepositoryImpl({required NotificationDataSource remote})
    : _remote = remote;

  final NotificationDataSource _remote;

  @override
  Stream<List<NotificationItem>> watchNotifications() {
    return _remote.watchNotifications().map(
      (models) => models.map((m) => m.toEntity()).toList(),
    );
  }

  @override
  Future<Either<Failure, List<NotificationItem>>> getNotifications({
    required int limit,
    required int offset,
  }) async {
    try {
      final List<NotificationModel> models = await _remote.fetchNotifications(
        limit: limit,
        offset: offset,
      );
      final List<NotificationItem> items = models
          .map((m) => m.toEntity())
          .toList();
      return Right<Failure, List<NotificationItem>>(items);
    } catch (e, st) {
      AppLogger.error('notifications.get', e, st);
      return Left<Failure, List<NotificationItem>>(
        ErrorMapper.toFailure(e, st),
      );
    }
  }

  @override
  Future<Either<Failure, int>> getUnreadCount() async {
    try {
      final int count = await _remote.getUnreadCount();
      return Right<Failure, int>(count);
    } catch (e, st) {
      AppLogger.error('notifications.unread_count', e, st);
      return Left<Failure, int>(ErrorMapper.toFailure(e, st));
    }
  }

  @override
  Future<Either<Failure, void>> markAsRead({
    required String notificationId,
  }) async {
    try {
      await _remote.markAsRead(notificationId: notificationId);
      return Right<Failure, void>(null);
    } catch (e, st) {
      AppLogger.error('notifications.mark_read', e, st);
      return Left<Failure, void>(ErrorMapper.toFailure(e, st));
    }
  }

  @override
  Future<Either<Failure, void>> markAllAsRead() async {
    try {
      await _remote.markAllAsRead();
      return Right<Failure, void>(null);
    } catch (e, st) {
      AppLogger.error('notifications.mark_all_read', e, st);
      return Left<Failure, void>(ErrorMapper.toFailure(e, st));
    }
  }

  @override
  Future<Either<Failure, void>> deleteNotification({
    required String notificationId,
  }) async {
    try {
      await _remote.deleteNotification(notificationId: notificationId);
      return Right<Failure, void>(null);
    } catch (e, st) {
      AppLogger.error('notifications.delete', e, st);
      return Left<Failure, void>(ErrorMapper.toFailure(e, st));
    }
  }
}
