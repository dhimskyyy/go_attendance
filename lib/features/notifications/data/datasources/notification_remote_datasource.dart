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
  Stream<List<NotificationModel>> watchNotifications() async* {
    while (true) {
      try {
        final List<Map<String, dynamic>> rows = await _supabase
            .table('notifications')
            .select()
            .order('created_at', ascending: false)
            .limit(50);

        yield rows.map(NotificationModel.fromJson).toList();

        await Future.delayed(const Duration(seconds: 5));
      } catch (_) {
        await Future.delayed(const Duration(seconds: 10));
      }
    }
  }
}
