import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Local notification facade. Push delivery is a Phase 2 feature; this
/// service covers local banners and the iOS in-app notification surface.
abstract interface class NotificationService {
  Future<void> init();
  Future<void> showLocal({
    required String title,
    required String? body,
    String? route,
  });
}

class FlutterLocalNotificationsService implements NotificationService {
  FlutterLocalNotificationsService([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;

  @override
  Future<void> init() async {
    if (_initialized) return;

    const InitializationSettings init = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    );

    await _plugin.initialize(init);
    _initialized = true;
  }

  @override
  Future<void> showLocal({
    required String title,
    required String? body,
    String? route,
  }) async {
    if (!_initialized) await init();

    const NotificationDetails details = NotificationDetails(
      android: AndroidNotificationDetails(
        'go_attendance_default',
        'General',
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(),
    );

    try {
      await _plugin.show(
        DateTime.now().millisecondsSinceEpoch.remainder(1 << 31),
        title,
        body,
        details,
        payload: route,
      );
    } catch (e) {
      if (kDebugMode) {
        // ignore: avoid_print
        print('Notification show failed: $e');
      }
    }
  }
}

final Provider<NotificationService> notificationServiceProvider =
    Provider<NotificationService>(
      (Ref ref) => FlutterLocalNotificationsService(),
    );
