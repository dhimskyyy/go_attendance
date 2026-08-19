import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;

/// Local notification facade. Push delivery is a Phase 2 feature; this
/// service covers local banners and the iOS in-app notification surface.
///
/// Since MVP ships on a free Apple account (no APNs), daily attendance
/// reminders are delivered as **scheduled local notifications** via
/// `zonedSchedule`. They fire even when the app is terminated because the OS
/// owns the pending-notification queue (PRD §12.5, NFR-4).
abstract interface class NotificationService {
  /// Initialises the plugin (idempotent) and requests display permissions.
  Future<void> init();

  /// Routes taps on delivered notifications to the given handler.
  Future<void> configureTapHandler(void Function(String route) handler);

  /// Shows an immediate local banner (used for in-app feedback).
  Future<void> showLocal({
    required String title,
    required String? body,
    String? route,
  });

  /// Schedules the daily one-shot reminders:
  ///   * 05:30  — check-in reminder (30 min before the 06:00 gate, BR-3).
  ///   * 15:30  — check-out reminder (30 min before the 16:00 gate, BR-4).
  /// Repeated every day at those times via [tz.zonedSchedule].
  Future<void> scheduleDailyReminders({required String timeZone});

  /// Cancels the scheduled daily reminders (e.g. on sign-out).
  Future<void> cancelScheduledReminders();
}

class FlutterLocalNotificationsService implements NotificationService {
  FlutterLocalNotificationsService([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const int _checkInReminderId = 1001;
  static const int _checkOutReminderId = 1002;
  static const Duration _checkInTime = Duration(hours: 5, minutes: 30);
  static const Duration _checkOutTime = Duration(hours: 15, minutes: 30);

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;
  void Function(String route)? _tapHandler;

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

    await _plugin.initialize(
      init,
      onDidReceiveNotificationResponse: _handleTap,
      onDidReceiveBackgroundNotificationResponse: _handleTap,
    );

    // Display permission must be granted or scheduled banners never surface in
    // the notification panel (free-account path — no APNs involved).
    try {
      await _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >()
          ?.requestPermissions(alert: true, badge: true, sound: true);
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
    } catch (e) {
      if (kDebugMode) {
        // ignore: avoid_print
        print('Notification permission request failed: $e');
      }
    }

    _initialized = true;
  }

  @override
  Future<void> configureTapHandler(void Function(String route) handler) async {
    _tapHandler = handler;
    await init();

    // App launched by tapping a notification from a terminated state: the
    // `onDidReceiveNotificationResponse` callback never fires for this case,
    // so read the launch details explicitly.
    final NotificationAppLaunchDetails? details = await _plugin
        .getNotificationAppLaunchDetails();
    if (details?.didNotificationLaunchApp ?? false) {
      final String? payload = details?.notificationResponse?.payload;
      if (payload != null && payload.isNotEmpty) handler(payload);
    }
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

  @override
  Future<void> scheduleDailyReminders({required String timeZone}) async {
    if (!_initialized) await init();

    await cancelScheduledReminders();

    final tz.Location loc = tz.getLocation(timeZone);
    final tz.TZDateTime now = tz.TZDateTime.now(loc);
    final tz.TZDateTime today = tz.TZDateTime(
      loc,
      now.year,
      now.month,
      now.day,
    );

    await _scheduleOne(
      id: _checkInReminderId,
      scheduledFor: today.add(_checkInTime),
      title: 'Waktunya check-in',
      body: 'Presensi masuk dibuka 30 menit lagi. Siapkan kehadiran Anda.',
      payload: '/checkin',
    );
    await _scheduleOne(
      id: _checkOutReminderId,
      scheduledFor: today.add(_checkOutTime),
      title: 'Waktunya check-out',
      body: 'Presensi keluar dibuka 30 menit lagi. Jangan lupa check-out.',
      payload: '/checkout',
    );
  }

  @override
  Future<void> cancelScheduledReminders() async {
    await _plugin.cancel(_checkInReminderId);
    await _plugin.cancel(_checkOutReminderId);
  }

  Future<void> _scheduleOne({
    required int id,
    required tz.TZDateTime scheduledFor,
    required String title,
    required String body,
    required String payload,
  }) async {
    await _plugin.zonedSchedule(
      id,
      title,
      body,
      scheduledFor,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'go_attendance_reminders',
          'Reminders',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      payload: payload,
    );
  }

  void _handleTap(NotificationResponse response) {
    final String? route = response.payload;
    final void Function(String route)? handler = _tapHandler;
    if (route != null && route.isNotEmpty && handler != null) {
      handler(route);
    }
  }
}

final Provider<NotificationService> notificationServiceProvider =
    Provider<NotificationService>(
      (Ref ref) => FlutterLocalNotificationsService(),
    );