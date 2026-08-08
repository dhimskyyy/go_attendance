import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/routing/app_router.dart';
import '../core/theme/app_theme.dart';

/// Root widget. Owns the [MaterialApp.router] and the application-wide theme.
///
/// All actual routing decisions live in [routerProvider] so route changes can
/// react to auth/role state via Riverpod.
class GoAttendanceApp extends ConsumerWidget {
  const GoAttendanceApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final GoRouter router = ref.watch(routerProvider).router;

    return MaterialApp.router(
      title: 'Go Attendance',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      routerConfig: router,
    );
  }
}
