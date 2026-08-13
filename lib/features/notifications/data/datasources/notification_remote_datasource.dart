import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../../../services/supabase_service.dart';
import '../models/notification_model.dart';

abstract interface class NotificationDataSource {
  Future<List<NotificationModel>> fetchNotifications({
    required int limit,
    required int offset,
  });

  Future<int> getUnreadCount();

  Future<void> markAsRead({required String notificationId});

  Future<void> markAllAsRead();

  Stream<List<NotificationModel>> watchNotifications();
}

class NotificationRemoteDataSource implements NotificationDataSource {
  NotificationRemoteDataSource({required SupabaseService supabase})
    : _supabase = supabase;

  final SupabaseService _supabase;

  @override
  Future<List<NotificationModel>> fetchNotifications({
    required int limit,
    required int offset,
  }) async {
    final List<Map<String, dynamic>> rows = await _supabase
        .table('notifications')
        .select()
        .order('created_at', ascending: false)
        .range(offset, offset + limit - 1);

    return rows.map(NotificationModel.fromJson).toList();
  }

  @override
  Future<int> getUnreadCount() async {
    final List<Map<String, dynamic>> rows = await _supabase
        .table('notifications')
        .select('id')
        .eq('is_read', false);

    return rows.length;
  }

  @override
  Future<void> markAsRead({required String notificationId}) async {
    await _supabase
        .table('notifications')
        .update({'is_read': true})
        .eq('id', notificationId);
  }

  @override
  Future<void> markAllAsRead() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return;

    await _supabase
        .table('notifications')
        .update({'is_read': true})
        .eq('user_id', userId);
  }

  @override
  Stream<List<NotificationModel>> watchNotifications() {
    final controller = StreamController<List<NotificationModel>>();
    final userId = _supabase.auth.currentUser?.id;

    if (userId == null) {
      controller.add([]);
      controller.close();
      return controller.stream;
    }

    Future<void> fetchAndEmit() async {
      try {
        final List<Map<String, dynamic>> rows = await _supabase
            .table('notifications')
            .select()
            .eq('user_id', userId)
            .order('created_at', ascending: false)
            .limit(50);
        controller.add(rows.map(NotificationModel.fromJson).toList());
      } catch (_) {
        controller.add([]);
      }
    }

    final channel = _supabase.channel('notifications:$userId');

    channel
        .onPostgresChanges(
          event: sb.PostgresChangeEvent.all,
          schema: 'public',
          table: 'notifications',
          filter: sb.PostgresChangeFilter(
            type: sb.PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (_) => fetchAndEmit(),
        )
        .subscribe((_, __) {});

    fetchAndEmit();

    controller.onCancel = () {
      _supabase.client.removeChannel(channel);
    };

    return controller.stream;
  }
}
