import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../core/routing/app_router.dart';
import '../core/routing/routes.dart';
import '../core/theme/app_theme.dart';

/// Root widget. Owns the [MaterialApp.router] and the application-wide theme.
///
/// All actual routing decisions live in [routerProvider] so route changes can
/// react to auth/role state via Riverpod.
class GoAttendanceApp extends ConsumerStatefulWidget {
  const GoAttendanceApp({super.key});

  @override
  ConsumerState<GoAttendanceApp> createState() => _GoAttendanceAppState();
}

class _GoAttendanceAppState extends ConsumerState<GoAttendanceApp> {
  StreamSubscription<sb.AuthState>? _authSub;

  @override
  void initState() {
    super.initState();
    _listenAuthState();
  }

  void _listenAuthState() {
    final sb.SupabaseClient client = sb.Supabase.instance.client;

    _authSub = client.auth.onAuthStateChange.listen((sb.AuthState data) {
      final sb.AuthChangeEvent event = data.event;

      if (event == sb.AuthChangeEvent.passwordRecovery) {
        // Supabase has already exchanged the deep link tokens for a session.
        // Navigate to the reset password screen where the user can set a new
        // password. No URI/tokens needed — the session is already active.
        if (mounted) {
          final GoRouter router = ref.read(routerProvider).router;
          router.go(Routes.resetPassword);
        }
      }
    });
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
