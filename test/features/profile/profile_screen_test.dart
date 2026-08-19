import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_attendance/core/constants/enums.dart';
import 'package:go_attendance/core/theme/app_theme.dart';
import 'package:go_attendance/features/auth/domain/entities/profile.dart';
import 'package:go_attendance/features/auth/presentation/providers/auth_providers.dart';
import 'package:go_attendance/features/profile/data/providers/profile_data_providers.dart';
import 'package:go_attendance/features/profile/presentation/screens/profile_screen.dart';

void main() {
  testWidgets('renders loading state', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentProfileSelectorProvider.overrideWithValue(
            const Profile(
              id: 'u1',
              schoolId: 's1',
              role: UserRole.teacher,
              fullName: 'Test User',
              email: 'test@test.com',
            ),
          ),
          profileFutureProvider.overrideWith(
            (ref) async => const Profile(
              id: 'u1',
              schoolId: 's1',
              role: UserRole.teacher,
              fullName: 'Test User',
              email: 'test@test.com',
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const ProfileScreen(),
        ),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('renders profile data', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentProfileSelectorProvider.overrideWithValue(
            const Profile(
              id: 'u1',
              schoolId: 's1',
              role: UserRole.teacher,
              fullName: 'Budi Santoso',
              email: 'budi@test.com',
              nip: '12345',
              phone: '08123456789',
              position: 'Guru Matematika',
            ),
          ),
          profileFutureProvider.overrideWith(
            (ref) async => const Profile(
              id: 'u1',
              schoolId: 's1',
              role: UserRole.teacher,
              fullName: 'Budi Santoso',
              email: 'budi@test.com',
              nip: '12345',
              phone: '08123456789',
              position: 'Guru Matematika',
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const ProfileScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('Profil'), findsOneWidget);
    expect(find.text('Budi Santoso'), findsWidgets);
    expect(find.text('12345'), findsOneWidget);
    expect(find.text('08123456789'), findsOneWidget);
    expect(find.text('budi@test.com'), findsOneWidget);
    expect(find.text('Guru Matematika'), findsOneWidget);
  });

  testWidgets('renders Posisi as Admin for admin role', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentProfileSelectorProvider.overrideWithValue(
            const Profile(
              id: 'a1',
              schoolId: 's1',
              role: UserRole.admin,
              fullName: 'Sari Admin',
              email: 'admin@test.com',
              position: 'Guru IPA',
            ),
          ),
          profileFutureProvider.overrideWith(
            (ref) async => const Profile(
              id: 'a1',
              schoolId: 's1',
              role: UserRole.admin,
              fullName: 'Sari Admin',
              email: 'admin@test.com',
              position: 'Guru IPA',
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const ProfileScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    // Even though the stored position says 'Guru IPA', admin role must render 'Admin'.
    expect(find.text('Admin'), findsOneWidget);
    expect(find.text('Guru IPA'), findsNothing);
  });

  testWidgets('shows action buttons', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentProfileSelectorProvider.overrideWithValue(
            const Profile(
              id: 'u1',
              schoolId: 's1',
              role: UserRole.teacher,
              fullName: 'Test User',
              email: 'test@test.com',
            ),
          ),
          profileFutureProvider.overrideWith(
            (ref) async => const Profile(
              id: 'u1',
              schoolId: 's1',
              role: UserRole.teacher,
              fullName: 'Test User',
              email: 'test@test.com',
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const ProfileScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('Edit Profil'), findsOneWidget);
    expect(find.text('Ubah Password'), findsOneWidget);
    expect(find.text('Logout'), findsOneWidget);
  });

  testWidgets('renders error state', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentProfileSelectorProvider.overrideWithValue(
            const Profile(
              id: 'u1',
              schoolId: 's1',
              role: UserRole.teacher,
              fullName: 'Test User',
              email: 'test@test.com',
            ),
          ),
          profileFutureProvider.overrideWith(
            (ref) async => throw Exception('Failed to load profile'),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const ProfileScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('shows logout confirmation dialog', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentProfileSelectorProvider.overrideWithValue(
            const Profile(
              id: 'u1',
              schoolId: 's1',
              role: UserRole.teacher,
              fullName: 'Test User',
              email: 'test@test.com',
            ),
          ),
          profileFutureProvider.overrideWith(
            (ref) async => const Profile(
              id: 'u1',
              schoolId: 's1',
              role: UserRole.teacher,
              fullName: 'Test User',
              email: 'test@test.com',
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const ProfileScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final logoutBtn = find.text('Logout');
    await tester.ensureVisible(logoutBtn);
    await tester.tap(logoutBtn);
    await tester.pumpAndSettle();
    expect(find.text('Anda yakin ingin logout?'), findsOneWidget);
    expect(find.text('Batal'), findsOneWidget);
    expect(find.text('Ya'), findsOneWidget);
  });
}
