import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_attendance/core/constants/enums.dart';
import 'package:go_attendance/core/theme/app_theme.dart';
import 'package:go_attendance/features/notifications/domain/entities/notification_item.dart';
import 'package:go_attendance/features/notifications/presentation/providers/notifications_providers.dart';
import 'package:go_attendance/features/notifications/presentation/screens/notifications_screen.dart';

void main() {
  testWidgets('renders loading state', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationsNotifierProvider.overrideWith(() => _FakeNotificationsLoading()),
          unreadCountNotifierProvider.overrideWith(() => _FakeUnreadCountZero()),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const NotificationsScreen()),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('renders empty state', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationsNotifierProvider.overrideWith(() => _FakeNotificationsEmpty()),
          unreadCountNotifierProvider.overrideWith(() => _FakeUnreadCountZero()),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const NotificationsScreen()),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('Tidak ada notifikasi.'), findsOneWidget);
  });

  testWidgets('renders notification list', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationsNotifierProvider.overrideWith(() => _FakeNotificationsData([
            NotificationItem(
              id: 'n1',
              userId: 'u1',
              type: NotificationType.attendanceSuccess,
              title: 'Presensi Berhasil',
              body: 'Anda telah melakukan presensi masuk.',
              isRead: false,
              createdAt: DateTime.now().subtract(const Duration(minutes: 5)),
              attendanceId: 'a1',
            ),
            NotificationItem(
              id: 'n2',
              userId: 'u1',
              type: NotificationType.checkoutReminder,
              title: 'Pengingat Check-Out',
              body: 'Jangan lupa melakukan check-out.',
              isRead: true,
              createdAt: DateTime.now().subtract(const Duration(hours: 2)),
              attendanceId: null,
            ),
          ])),
          unreadCountNotifierProvider.overrideWith(() => _FakeUnreadCountOne()),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const NotificationsScreen()),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('Presensi Berhasil'), findsOneWidget);
    expect(find.text('Pengingat Check-Out'), findsOneWidget);
    expect(find.text('Notifikasi'), findsOneWidget);
  });

  testWidgets('renders error state', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationsNotifierProvider.overrideWith(() => _FakeNotificationsError()),
          unreadCountNotifierProvider.overrideWith(() => _FakeUnreadCountZero()),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const NotificationsScreen()),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('Retry'), findsOneWidget);
  });
}

class _FakeNotificationsBase extends StreamNotifier<List<NotificationItem>>
    implements NotificationsNotifier {
  @override
  Stream<List<NotificationItem>> build() => const Stream.empty();

  @override
  void markReadLocally(String notificationId) {}

  @override
  void removeLocally(String notificationId) {}
}

class _FakeNotificationsEmpty extends _FakeNotificationsBase {
  @override
  Stream<List<NotificationItem>> build() => Stream.value([]);
}

class _FakeNotificationsData extends _FakeNotificationsBase {
  _FakeNotificationsData(this._items);
  final List<NotificationItem> _items;
  @override
  Stream<List<NotificationItem>> build() => Stream.value(_items);
}

class _FakeNotificationsError extends _FakeNotificationsBase {
  @override
  Stream<List<NotificationItem>> build() => Stream.error(Exception('Network error'));
}

class _FakeNotificationsLoading extends _FakeNotificationsBase {
  @override
  Stream<List<NotificationItem>> build() => const Stream.empty();
}

class _FakeUnreadCountBase extends AutoDisposeAsyncNotifier<int>
    implements UnreadCountNotifier {
  @override
  Future<int> build() async => 0;
  @override
  Future<void> refresh() async {}
}

class _FakeUnreadCountZero extends _FakeUnreadCountBase {
  @override
  Future<int> build() async => 0;
}

class _FakeUnreadCountOne extends _FakeUnreadCountBase {
  @override
  Future<int> build() async => 1;
}
