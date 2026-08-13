import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timezone/data/latest.dart' as tz;

import 'app/app.dart';
import 'app/app_observer.dart';
import 'core/config/app_constants.dart';
import 'core/config/env.dart';
import 'core/utils/logger.dart';

/// Composition root.
///
/// Initialises Flutter binding, Hive, Supabase, and the global error zone, then
/// hands control to [GoAttendanceApp] inside a [ProviderScope].
///
/// Order matters:
/// 1. `WidgetsFlutterBinding.ensureInitialized()` is required before any
///    platform channel call (Hive init, Supabase init, notifications).
/// 2. `Env.fromDartDefine()` reads `--dart-define` values for Supabase URL and
///    anon key. Tests override [envProvider] so this value is unused in tests.
/// 3. `Supabase.initialize()` must happen before any widget tries to talk to
///    Supabase; storage buckets, auth, and RPCs all depend on it.
/// 4. `runZonedGuarded` catches async errors that escape the framework so they
///    surface in logs (and, later, a crash reporter) instead of vanishing.
Future<void> bootstrap() async {
  runZonedGuarded<Future<void>>(
    () async {
      WidgetsFlutterBinding.ensureInitialized();

      await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
      ]);

      final Env env = Env.fromDartDefine();

      tz.initializeTimeZones();

      await Hive.initFlutter();
      await _openHiveBoxes();

      await Supabase.initialize(
        url: env.supabaseUrl,
        // ignore: deprecated_member_use
        anonKey: env.supabaseAnonKey,
      );

      FlutterError.onError = (FlutterErrorDetails details) {
        FlutterError.presentError(details);
        AppLogger.error('flutter', details.exception, details.stack);
      };

      runApp(
        ProviderScope(
          overrides: <Override>[envProvider.overrideWithValue(env)],
          observers: <ProviderObserver>[AppProviderObserver()],
          child: const GoAttendanceApp(),
        ),
      );
    },
    (Object error, StackTrace stack) {
      AppLogger.error('zone', error, stack);
    },
  );
}

Future<void> _openHiveBoxes() async {
  // Boxes used by the read-cache layer. Opening here makes them available to
  // any service / repository that calls `Hive.box(name)` later.
  await Future.wait<dynamic>(<Future<dynamic>>[
    Hive.openBox<String>('today_attendance'),
    Hive.openBox<String>('profile'),
    Hive.openBox<String>('settings'),
    Hive.openBox<String>(AppConstants.historyBox),
  ]);
}

/// Public helper for tests and integration tests that need to reset the
/// Supabase client between cases.
@visibleForTesting
Future<void> resetForTesting() async {
  // Intentionally left empty; tests can override providers in their setUp.
}
