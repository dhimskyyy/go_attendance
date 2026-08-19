import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../services/supabase_service.dart';
import '../../domain/repositories/notification_repository.dart';
import '../../domain/usecases/notification_usecases.dart';
import '../datasources/notification_remote_datasource.dart';
import '../repositories/notification_repository_impl.dart';

final notificationRemoteDataSourceProvider = Provider<NotificationDataSource>(
  (ref) => NotificationRemoteDataSource(
    supabase: ref.watch(supabaseServiceProvider),
  ),
);

final notificationRepositoryProvider = Provider<NotificationRepository>(
  (ref) => NotificationRepositoryImpl(
    remote: ref.watch(notificationRemoteDataSourceProvider),
  ),
);

final markAllAsReadUseCaseProvider = Provider<MarkAllAsRead>(
  (ref) => MarkAllAsRead(ref.watch(notificationRepositoryProvider)),
);

final markAsReadUseCaseProvider = Provider<MarkAsRead>(
  (ref) => MarkAsRead(ref.watch(notificationRepositoryProvider)),
);

final deleteNotificationUseCaseProvider = Provider<DeleteNotification>(
  (ref) => DeleteNotification(ref.watch(notificationRepositoryProvider)),
);
