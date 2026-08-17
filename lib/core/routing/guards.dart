import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/domain/entities/profile.dart';
import '../../features/auth/presentation/providers/auth_providers.dart';
import '../constants/enums.dart';
import 'routes.dart';

class RouteGuards {
  const RouteGuards._();

  static const Set<String> _publicRoutes = <String>{
    Routes.login,
    Routes.register,
    Routes.forgot,
    Routes.resetPassword,
  };

  static String? redirect(Ref ref, GoRouterState state) {
    final AsyncValue<Profile?> auth = ref.read(currentProfileProvider);
    final String location = state.matchedLocation;

    // While auth state is unknown, only allow splash and public routes.
    if (auth.isLoading) {
      return location == Routes.splash ? null : Routes.splash;
    }

    final Profile? profile = auth.valueOrNull;

    // If auth failed at splash, stay on splash to show error + retry.
    if (auth.hasError && location == Routes.splash) {
      return null;
    }

    // Not signed in → only public routes.
    if (profile == null) {
      if (location == Routes.splash) {
        return Routes.login;
      }
      return _publicRoutes.contains(location) ? null : Routes.login;
    }

    final bool inAdminSpace = location.startsWith('/admin');
    final bool onPublicAuthRoute =
        _publicRoutes.contains(location) || location == Routes.splash;

    // Already signed in: don't sit on splash/login/register/forgot.
    if (onPublicAuthRoute) {
      return profile.role == UserRole.admin ? Routes.adminHome : Routes.home;
    }

    if (profile.role == UserRole.admin) {
      if (!inAdminSpace &&
          !location.startsWith('/attendance') &&
          location != Routes.profileEdit &&
          location != Routes.profilePassword &&
          location != Routes.settings &&
          location != Routes.face &&
          location != Routes.checkIn &&
          location != Routes.checkOut) {
        return Routes.adminHome;
      }
    } else if (profile.role == UserRole.teacher) {
      if (inAdminSpace) return Routes.home;
    }

    return null;
  }
}
