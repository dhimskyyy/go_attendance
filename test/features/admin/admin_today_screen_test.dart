import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_attendance/core/constants/enums.dart';
import 'package:go_attendance/core/theme/app_theme.dart';
import 'package:go_attendance/features/admin/domain/entities/today_attendance_item.dart';
import 'package:go_attendance/features/admin/presentation/providers/admin_providers.dart';
import 'package:go_attendance/features/admin/presentation/screens/admin_today_screen.dart';
import 'package:go_attendance/features/admin/presentation/widgets/admin_loading.dart';
import 'package:go_attendance/features/auth/domain/entities/profile.dart';
import 'package:go_attendance/features/auth/presentation/providers/auth_providers.dart';

void main() {
  testWidgets('renders loading skeleton', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentProfileSelectorProvider.overrideWithValue(
            const Profile(
              id: 'u1', schoolId: 's1', role: UserRole.admin,
              fullName: 'Admin', email: 'admin@test.com',
            ),
          ),
          todayAttendanceAdminProvider.overrideWith(
            (ref) => const Stream<List<TodayAttendanceItem>>.empty(),
          ),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const AdminTodayScreen()),
      ),
    );
    expect(find.byType(AdminLoading), findsOneWidget);
  });

  testWidgets('renders search field and filter chips', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentProfileSelectorProvider.overrideWithValue(
            const Profile(
              id: 'u1', schoolId: 's1', role: UserRole.admin,
              fullName: 'Admin', email: 'admin@test.com',
            ),
          ),
          todayAttendanceAdminProvider.overrideWith(
            (ref) => Stream.value([]),
          ),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const AdminTodayScreen()),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('Presensi Hari Ini'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('renders attendance list', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentProfileSelectorProvider.overrideWithValue(
            const Profile(
              id: 'u1', schoolId: 's1', role: UserRole.admin,
              fullName: 'Admin', email: 'admin@test.com',
            ),
          ),
          todayAttendanceAdminProvider.overrideWith(
            (ref) => Stream.value([
              TodayAttendanceItem(
                attendanceId: 'a1',
                teacherId: 't1',
                teacherName: 'Budi Santoso',
                teacherNip: '12345',
                teacherAvatarUrl: null,
                status: AttendanceStatus.present,
                isLate: false,
                checkInAt: DateTime(2026, 8, 17, 7, 0),
                checkOutAt: null,
                distanceM: 150,
                processingStatus: ProcessingStatus.valid,
              ),
            ]),
          ),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const AdminTodayScreen()),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('Budi Santoso'), findsOneWidget);
    expect(find.textContaining('12345'), findsOneWidget);
  });

  testWidgets('renders error state with retry', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentProfileSelectorProvider.overrideWithValue(
            const Profile(
              id: 'u1', schoolId: 's1', role: UserRole.admin,
              fullName: 'Admin', email: 'admin@test.com',
            ),
          ),
          todayAttendanceAdminProvider.overrideWith(
            (ref) => Stream.error(Exception('Network error')),
          ),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const AdminTodayScreen()),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('Retry'), findsOneWidget);
  });
}
