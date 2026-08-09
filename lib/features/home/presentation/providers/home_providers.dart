import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/network/connectivity_service.dart';
import '../../../../services/cache_service.dart';
import '../../../../services/location_service.dart';
import '../../../../services/supabase_service.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/datasources/home_remote_datasource.dart';
import '../../data/repositories/home_repository_impl.dart';
import '../../domain/entities/school.dart';
import '../../domain/entities/today_attendance.dart';
import '../../domain/repositories/home_repository.dart';
import '../../domain/value_objects/geo_point.dart';

/// Home remote data source provider.
final Provider<HomeDataSource> homeRemoteDataSourceProvider =
    Provider<HomeDataSource>(
      (Ref ref) => HomeRemoteDataSource(
        supabase: ref.watch(supabaseServiceProvider),
        connectivity: ref.watch(connectivityServiceProvider),
      ),
    );

/// Home repository provider.
final Provider<HomeRepository> homeRepositoryProvider =
    Provider<HomeRepository>(
      (Ref ref) => HomeRepositoryImpl(
        remote: ref.watch(homeRemoteDataSourceProvider),
        cache: ref.watch(cacheServiceProvider),
      ),
    );

/// School entity for the current teacher's school.
final FutureProvider<School> schoolProvider = FutureProvider<School>((
  Ref ref,
) async {
  final profile = ref.watch(currentProfileSelectorProvider);
  if (profile == null) {
    throw const ValidationFailure(
      'No active profile.',
      ValidationReason.noCheckIn,
    );
  }
  final result = await ref
      .watch(homeRepositoryProvider)
      .fetchSchool(profile.schoolId);
  return result.fold((Failure f) => throw f, (School s) => s);
});

/// Cache-first read of today's attendance row.
final FutureProvider<TodayAttendance> todayAttendanceProvider =
    FutureProvider<TodayAttendance>((Ref ref) async {
      final profile = ref.watch(currentProfileSelectorProvider);
      if (profile == null) {
        throw const ValidationFailure(
          'No active profile.',
          ValidationReason.noCheckIn,
        );
      }
      final now = DateTime.now();
      final result = await ref
          .watch(homeRepositoryProvider)
          .getTodayAttendanceCached(teacherId: profile.id, date: now);
      return result.fold((Failure f) => throw f, (TodayAttendance t) => t);
    });

/// Monthly attendance roll-up.
final FutureProvider<MonthlySummary> monthlySummaryProvider =
    FutureProvider<MonthlySummary>((Ref ref) async {
      final profile = ref.watch(currentProfileSelectorProvider);
      if (profile == null) {
        throw const ValidationFailure(
          'No active profile.',
          ValidationReason.noCheckIn,
        );
      }
      final now = DateTime.now();
      final result = await ref
          .watch(homeRepositoryProvider)
          .fetchMonthlySummary(teacherId: profile.id, month: now);
      return result.fold((Failure f) => throw f, (MonthlySummary m) => m);
    });

/// Live location stream (high accuracy). Errors come through as thrown
/// exceptions so the consuming widget can use AsyncValue to render its
/// state.
final StreamProvider<GeoPoint> locationStreamProvider =
    StreamProvider<GeoPoint>((Ref ref) async* {
      final LocationService svc = ref.watch(locationServiceProvider);
      await svc.isServiceEnabled();
      await svc.ensurePermission();
      yield* svc.stream();
    });

/// One-second ticking clock. Wrapped as a [StreamProvider] so widgets that
/// only need the time (e.g. the [RealtimeClock] leaf) rebuild independently
/// of the rest of the home dashboard (TDD §5.10).
final StreamProvider<DateTime> clockProvider = StreamProvider<DateTime>((
  Ref ref,
) {
  final StreamController<DateTime> controller = StreamController<DateTime>();
  final Timer timer = Timer.periodic(const Duration(seconds: 1), (_) {
    controller.add(DateTime.now());
  });
  controller.add(DateTime.now());
  ref.onDispose(() {
    timer.cancel();
    controller.close();
  });
  return controller.stream;
});

/// Whether to render the live [MiniMap]. Tests override to `false` because
/// `google_maps_flutter` cannot initialise in a headless widget test.
final Provider<bool> showMapProvider = Provider<bool>((_) => true);
