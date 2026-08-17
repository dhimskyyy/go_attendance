import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/admin/presentation/screens/admin_dashboard_screen.dart';
import '../../features/admin/presentation/screens/admin_recap_screen.dart';
import '../../features/admin/presentation/screens/admin_stats_screen.dart';
import '../../features/admin/presentation/screens/admin_teachers_screen.dart';
import '../../features/admin/presentation/screens/admin_today_screen.dart';
import '../../features/admin/presentation/screens/teacher_detail_screen.dart';
import '../../features/history/presentation/screens/history_screen.dart';
import '../../features/history/presentation/screens/attendance_detail_screen.dart';
import '../../features/attendance/presentation/screens/check_in_screen.dart';
import '../../features/attendance/presentation/screens/check_out_screen.dart';
import '../../features/face/presentation/screens/face_verification_screen.dart';
import '../../features/home/presentation/screens/home_screen.dart';
import '../../features/notifications/presentation/screens/notifications_screen.dart';
import '../../features/profile/presentation/screens/edit_profile_screen.dart';
import '../../features/profile/presentation/screens/change_password_screen.dart';
import '../../features/profile/presentation/screens/profile_screen.dart';
import '../../features/settings/presentation/screens/settings_screen.dart';
import '../../features/auth/domain/entities/profile.dart';
import '../../features/auth/presentation/providers/auth_providers.dart';
import '../../features/auth/presentation/screens/forgot_password_screen.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/register_screen.dart';
import '../../features/auth/presentation/screens/reset_password_screen.dart';
import '../../features/splash/presentation/screens/splash_screen.dart';
import '../../shared/widgets/main_shell.dart';
import '../constants/enums.dart';
import 'guards.dart';
import 'routes.dart';

class GoAttendanceRouter {
  GoAttendanceRouter(this.ref);

  final Ref ref;

  late final GoRouter router = GoRouter(
    initialLocation: Routes.splash,
    refreshListenable: RouterRefreshNotifier(ref),
    redirect: (BuildContext context, GoRouterState state) =>
        RouteGuards.redirect(ref, state),
    routes: <RouteBase>[
      GoRoute(
        path: Routes.splash,
        name: 'splash',
        builder: (_, __) => const SplashScreen(),
      ),
      GoRoute(
        path: Routes.login,
        name: 'login',
        builder: (_, __) => const LoginScreen(),
      ),
      GoRoute(
        path: Routes.register,
        name: 'register',
        builder: (_, __) => const RegisterScreen(),
      ),
      GoRoute(
        path: Routes.forgot,
        name: 'forgot',
        builder: (_, __) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: Routes.resetPassword,
        name: 'reset_password',
        builder: (_, __) => const ResetPasswordScreen(),
      ),
      ShellRoute(
        builder: (_, __, Widget child) => MainShell(child: child),
        routes: <RouteBase>[
          GoRoute(
            path: Routes.home,
            name: 'home',
            builder: (_, __) => const HomeScreen(),
          ),
          GoRoute(
            path: Routes.history,
            name: 'history',
            builder: (_, __) => const HistoryScreen(),
          ),
          GoRoute(
            path: Routes.notifications,
            name: 'notifications',
            builder: (_, __) => const NotificationsScreen(),
          ),
          GoRoute(
            path: Routes.profile,
            name: 'profile',
            builder: (_, __) => const ProfileScreen(),
          ),
        ],
      ),
      GoRoute(
        path: Routes.checkIn,
        name: 'checkin',
        builder: (_, __) => const CheckInScreen(),
      ),
      GoRoute(
        path: Routes.checkOut,
        name: 'checkout',
        builder: (_, __) => const CheckOutScreen(),
      ),
      GoRoute(
        path: Routes.face,
        name: 'face',
        builder: (_, __) => const FaceVerificationScreen(),
      ),
      GoRoute(
        path: Routes.attendanceDetail,
        name: 'attendance_detail',
        builder: (BuildContext context, GoRouterState state) =>
            AttendanceDetailScreen(attendanceId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: Routes.profileEdit,
        name: 'profile_edit',
        builder: (_, __) => const EditProfileScreen(),
      ),
      GoRoute(
        path: Routes.profilePassword,
        name: 'profile_password',
        builder: (_, __) => const ChangePasswordScreen(),
      ),
      GoRoute(
        path: Routes.settings,
        name: 'settings',
        builder: (_, __) => const SettingsScreen(),
      ),
      ShellRoute(
        builder: (BuildContext _, GoRouterState _, Widget child) =>
            MainShell(role: UserRole.admin, child: child),
        routes: <RouteBase>[
          GoRoute(
            path: Routes.adminHome,
            name: 'admin',
            builder: (_, __) => const AdminDashboardScreen(),
          ),
          GoRoute(
            path: Routes.adminToday,
            name: 'admin_today',
            builder: (_, __) => const AdminTodayScreen(),
          ),
          GoRoute(
            path: Routes.adminTeachers,
            name: 'admin_teachers',
            builder: (_, __) => const AdminTeachersScreen(),
          ),
          GoRoute(
            path: Routes.adminTeacherDetail,
            name: 'admin_teacher_detail',
            builder: (BuildContext context, GoRouterState state) =>
                TeacherDetailScreen(id: state.pathParameters['id']!),
          ),
          GoRoute(
            path: Routes.adminRecap,
            name: 'admin_recap',
            builder: (_, __) => const AdminRecapScreen(),
          ),
          GoRoute(
            path: Routes.adminStats,
            name: 'admin_stats',
            builder: (_, __) => const AdminStatsScreen(),
          ),
          GoRoute(
            path: Routes.adminProfile,
            name: 'admin_profile',
            builder: (_, __) => const ProfileScreen(),
          ),
        ],
      ),
    ],
  );
}

/// Allows a Riverpod-driven router to refresh when auth state changes.
class RouterRefreshNotifier extends ChangeNotifier {
  RouterRefreshNotifier(Ref ref) {
    ref.listen<UserRole?>(
      currentRoleProvider,
      (_, UserRole? __) => notifyListeners(),
    );
    ref.listen<AsyncValue<Profile?>>(
      authControllerProvider,
      (_, AsyncValue<Profile?> __) => notifyListeners(),
    );
  }
}

/// Exposes the resolved [UserRole] for router guards. Null = signed out.
final Provider<UserRole?> currentRoleProvider = Provider<UserRole?>((Ref ref) {
  final AsyncValue<Profile?> auth = ref.watch(authControllerProvider);
  final Profile? profile = auth.valueOrNull;
  return profile?.role;
});

final Provider<GoAttendanceRouter> routerProvider =
    Provider<GoAttendanceRouter>((Ref ref) => GoAttendanceRouter(ref));
