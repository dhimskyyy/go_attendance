import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/routing/routes.dart';
import '../../../../services/location_service.dart';
import '../../../../shared/providers/connectivity_provider.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/error_retry.dart';
import '../../../../shared/widgets/gps_indicator.dart';
import '../../../../shared/widgets/primary_button.dart';
import '../../../../shared/widgets/realtime_clock.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../domain/entities/school.dart';
import '../../domain/entities/today_attendance.dart';
import '../../domain/repositories/home_repository.dart';
import '../../domain/value_objects/geo_point.dart';
import '../providers/home_providers.dart';
import '../widgets/attendance_card.dart';
import '../widgets/mini_map.dart';
import '../widgets/monthly_summary_chips.dart';

/// Teacher home dashboard. Loads school + today attendance + monthly summary
/// + live location in parallel, then renders the four UI states for each.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<bool> connectivity = ref.watch(connectivityProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        actions: <Widget>[
          if (connectivity.valueOrNull == false)
            const Padding(
              padding: EdgeInsets.only(right: 12),
              child: Center(
                child: Icon(Icons.wifi_off, color: Colors.redAccent),
              ),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(schoolProvider);
          ref.invalidate(todayAttendanceProvider);
          ref.invalidate(monthlySummaryProvider);
        },
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: const <Widget>[
            _Greeting(),
            SizedBox(height: 8),
            _SchoolTimezoneClock(),
            SizedBox(height: 16),
            _OfflineBanner(),
            SizedBox(height: 16),
            _AttendanceCardSection(),
            SizedBox(height: 16),
            _LocationSection(),
            SizedBox(height: 16),
            _MonthlySummarySection(),
            SizedBox(height: 24),
            _ActionButtons(),
            SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

class _Greeting extends ConsumerWidget {
  const _Greeting();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentProfileSelectorProvider);
    final DateTime now = DateTime.now();
    final String firstName = profile == null
        ? ''
        : profile.fullName.split(' ').first;
    final String greeting = _greeting(now.hour);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          '$greeting${firstName.isEmpty ? '' : ', $firstName'}',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        Text(
          'Today is ${_formatDate(now)}',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    );
  }

  String _greeting(int hour) {
    if (hour < 12) return 'Good morning';
    if (hour < 18) return 'Good afternoon';
    return 'Good evening';
  }

  String _formatDate(DateTime d) {
    final months = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final days = <String>['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final String wd = days[(d.weekday - 1) % 7];
    return '$wd, ${d.day} ${months[d.month - 1]} ${d.year}';
  }
}

class _SchoolTimezoneClock extends ConsumerWidget {
  const _SchoolTimezoneClock();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final schoolAsync = ref.watch(schoolProvider);
    final String tz = schoolAsync.valueOrNull?.timezone ?? 'Asia/Jakarta';
    return RealtimeClock(timezone: tz);
  }
}

class _OfflineBanner extends ConsumerWidget {
  const _OfflineBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final online = ref.watch(connectivityProvider).valueOrNull;
    if (online != false) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            Icons.wifi_off,
            color: Theme.of(context).colorScheme.onErrorContainer,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'You are offline. Cached data is shown.',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onErrorContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AttendanceCardSection extends ConsumerWidget {
  const _AttendanceCardSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<TodayAttendance> todayAsync = ref.watch(
      todayAttendanceProvider,
    );

    return todayAsync.when(
      loading: () => const _PlaceholderCard(
        height: 96,
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (Object e, _) {
        if (e is ValidationFailure && e.reason == ValidationReason.noCheckIn) {
          return const EmptyState(
            icon: Icons.event_busy_outlined,
            message: 'No profile loaded yet.',
          );
        }
        return ErrorRetry(
          message: "Could not load today's attendance.",
          onRetry: () async => ref.invalidate(todayAttendanceProvider),
        );
      },
      data: (TodayAttendance t) => AttendanceCard(today: t),
    );
  }
}

class _LocationSection extends ConsumerWidget {
  const _LocationSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<School> schoolAsync = ref.watch(schoolProvider);
    final AsyncValue<GeoPoint> locationAsync = ref.watch(
      locationStreamProvider,
    );

    if (schoolAsync.isLoading) {
      return const _PlaceholderCard(
        height: 240,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (schoolAsync.hasError) {
      return ErrorRetry(
        message: 'Could not load your school.',
        onRetry: () async => ref.invalidate(schoolProvider),
      );
    }
    final School school = schoolAsync.requireValue;

    final GpsState gpsState = _stateFor(locationAsync);
    final int? distanceMeters = _distance(school, locationAsync);
    final bool showMap = ref.watch(showMapProvider);

    return _PlaceholderCard(
      height: 280,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.all(12),
            child: GpsIndicator(
              state: gpsState,
              distanceMeters: distanceMeters,
              allowedRadiusM: school.allowedRadiusM,
            ),
          ),
          if (showMap)
            Expanded(
              child: MiniMap(
                schoolLat: school.latitude,
                schoolLng: school.longitude,
                schoolName: school.name,
                allowedRadiusM: school.allowedRadiusM,
                userLat: locationAsync.valueOrNull?.lat,
                userLng: locationAsync.valueOrNull?.lng,
              ),
            )
          else
            const Expanded(child: SizedBox.shrink()),
        ],
      ),
    );
  }

  GpsState _stateFor(AsyncValue<GeoPoint> locationAsync) {
    if (locationAsync.hasError) return GpsState.denied;
    if (locationAsync.isLoading) return GpsState.acquiring;
    return GpsState.ready;
  }

  int? _distance(School school, AsyncValue<GeoPoint> locationAsync) {
    final GeoPoint? p = locationAsync.valueOrNull;
    if (p == null) return null;
    final GeoPoint here = GeoPoint(lat: school.latitude, lng: school.longitude);
    return here.distanceTo(p).round();
  }
}

class _MonthlySummarySection extends ConsumerWidget {
  const _MonthlySummarySection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<MonthlySummary> monthlyAsync = ref.watch(
      monthlySummaryProvider,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            'This month',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        monthlyAsync.when(
          loading: () => const SizedBox(
            height: 48,
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (Object _, __) => const EmptyState(
            icon: Icons.bar_chart_outlined,
            message: 'Monthly summary not available.',
          ),
          data: (MonthlySummary m) => MonthlySummaryChips(summary: m),
        ),
      ],
    );
  }
}

class _ActionButtons extends ConsumerWidget {
  const _ActionButtons();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<TodayAttendance> todayAsync = ref.watch(
      todayAttendanceProvider,
    );
    final AsyncValue<GeoPoint> locationAsync = ref.watch(
      locationStreamProvider,
    );

    final bool locationDenied = locationAsync.hasError;
    final bool hasCheckedIn = todayAsync.valueOrNull?.hasCheckedIn ?? false;
    final bool hasCheckedOut = todayAsync.valueOrNull?.hasCheckedOut ?? false;
    final bool canCheckIn = !hasCheckedIn && !locationDenied;
    final bool canCheckOut = hasCheckedIn && !hasCheckedOut && !locationDenied;

    return Column(
      children: <Widget>[
        PrimaryButton(
          label: 'Check in',
          icon: Icons.login,
          onPressed: canCheckIn ? () => context.push(Routes.checkIn) : null,
          helper: locationDenied
              ? 'Location permission required.'
              : (canCheckIn
                    ? null
                    : 'Check-in window is 06:00–07:15 (server-validated).'),
        ),
        const SizedBox(height: 12),
        PrimaryButton(
          label: 'Check out',
          icon: Icons.logout,
          onPressed: canCheckOut ? () => context.push(Routes.checkOut) : null,
          helper: canCheckOut
              ? 'Available from 16:00.'
              : 'Available after 16:00 once you have checked in.',
        ),
        if (locationDenied) ...<Widget>[
          const SizedBox(height: 12),
          const _PermissionDeniedCta(),
        ],
      ],
    );
  }
}

class _PermissionDeniedCta extends ConsumerWidget {
  const _PermissionDeniedCta();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return OutlinedButton.icon(
      onPressed: () async {
        await ref.read(locationServiceProvider).openSettings();
      },
      icon: const Icon(Icons.settings),
      label: const Text('Open location settings'),
    );
  }
}

class _PlaceholderCard extends StatelessWidget {
  const _PlaceholderCard({required this.height, required this.child});
  final double height;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: SizedBox(height: height, child: child),
    );
  }
}
