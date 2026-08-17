import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/enums.dart';
import '../../core/routing/routes.dart';
import '../../features/notifications/presentation/providers/notifications_providers.dart';

/// Shell scaffold providing the role-aware bottom navigation.
///
/// Two instances are mounted by the router — one for teacher routes, one for
/// admin routes. The shell swaps its nav items based on [role].
class MainShell extends ConsumerWidget {
  const MainShell({
    required this.child,
    this.role = UserRole.teacher,
    super.key,
  });

  final Widget child;
  final UserRole role;

  static const List<_NavItem> _teacherItems = <_NavItem>[
    _NavItem(Routes.home, Icons.home_outlined, Icons.home, 'Home'),
    _NavItem(
      Routes.history,
      Icons.list_alt_outlined,
      Icons.list_alt,
      'History',
    ),
    _NavItem(
      Routes.notifications,
      Icons.notifications_outlined,
      Icons.notifications,
      'Alerts',
    ),
    _NavItem(Routes.profile, Icons.person_outline, Icons.person, 'Profile'),
  ];

  static const List<_NavItem> _adminItems = <_NavItem>[
    _NavItem(
      Routes.adminHome,
      Icons.dashboard_outlined,
      Icons.dashboard,
      'Home',
    ),
    _NavItem(
      Routes.adminToday,
      Icons.event_available_outlined,
      Icons.event_available,
      'Today',
    ),
    _NavItem(
      Routes.adminTeachers,
      Icons.people_outline,
      Icons.people,
      'Teachers',
    ),
    _NavItem(
      Routes.adminRecap,
      Icons.assessment_outlined,
      Icons.assessment,
      'Recap',
    ),
    _NavItem(Routes.adminProfile, Icons.person_outline, Icons.person, 'Profile'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<_NavItem> items = role == UserRole.admin
        ? _adminItems
        : _teacherItems;
    final String location = GoRouterState.of(context).matchedLocation;
    final int currentIndex = _selectedIndex(location, items);

    return Scaffold(
      body: child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: currentIndex,
        onDestinationSelected: (int index) => context.go(items[index].path),
        destinations: items
            .map((_NavItem i) {
              if (role == UserRole.teacher && i.path == Routes.notifications) {
                final unreadCount =
                    ref.watch(unreadCountNotifierProvider).valueOrNull ?? 0;
                return NavigationDestination(
                  icon: Badge(
                    isLabelVisible: unreadCount > 0,
                    label: Text(unreadCount > 99 ? '99+' : '$unreadCount'),
                    child: Icon(i.icon),
                  ),
                  selectedIcon: Badge(
                    isLabelVisible: unreadCount > 0,
                    label: Text(unreadCount > 99 ? '99+' : '$unreadCount'),
                    child: Icon(i.selectedIcon),
                  ),
                  label: i.label,
                );
              }
              return NavigationDestination(
                icon: Icon(i.icon),
                selectedIcon: Icon(i.selectedIcon),
                label: i.label,
              );
            })
            .toList(growable: false),
      ),
    );
  }
}

int _selectedIndex(String location, List<_NavItem> items) {
  int currentIndex = 0;
  int bestLen = -1;
  for (int i = 0; i < items.length; i++) {
    final String path = items[i].path;
    if (!_matchesLocation(location, path)) continue;
    if (path.length > bestLen) {
      bestLen = path.length;
      currentIndex = i;
    }
  }
  return currentIndex;
}

bool _matchesLocation(String location, String path) {
  if (location == path || location.startsWith('$path/')) return true;
  if (path == Routes.adminTeachers &&
      location.startsWith('/admin/teacher/')) {
    return true;
  }
  return false;
}

class _NavItem {
  const _NavItem(this.path, this.icon, this.selectedIcon, this.label);
  final String path;
  final IconData icon;
  final IconData selectedIcon;
  final String label;
}
