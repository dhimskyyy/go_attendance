import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routing/routes.dart';
import '../../../../core/utils/date_time_utils.dart';
import '../../../../shared/widgets/gps_indicator.dart';
import '../../../../shared/widgets/primary_button.dart';
import '../../../home/domain/entities/school.dart';
import '../../../home/domain/value_objects/geo_point.dart';
import '../../../home/presentation/providers/home_providers.dart';
import '../../../home/presentation/widgets/mini_map.dart';

const int kMaxCheckInRadiusM = 1000;

class CheckInScreen extends ConsumerWidget {
  const CheckInScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<School> schoolAsync = ref.watch(schoolProvider);
    final AsyncValue<GeoPoint> locationAsync = ref.watch(
      locationStreamProvider,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Check-in Verification')),
      body: schoolAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (School school) {
          final GpsState gpsState = _stateFor(locationAsync);
          final int? distanceMeters = _distance(school, locationAsync);
          final bool isGpsReady = gpsState == GpsState.ready;
          final bool isInRange =
              distanceMeters != null && distanceMeters <= kMaxCheckInRadiusM;

          final List<int> start = _hourMinute(school.checkinStart, 6, 0);
          final List<int> end = _hourMinute(school.ontimeThreshold, 7, 15);
          final ({int hour, int minute}) tod = DateTimeUtils.schoolTimeOfDay(
            DateTime.now(),
            school.timezone,
          );
          final int nowMinutes = tod.hour * 60 + tod.minute;
          final bool isTooEarly = nowMinutes < start[0] * 60 + start[1];
          final bool isTooLate = nowMinutes > end[0] * 60 + end[1];
          final bool isWindowOpen = !isTooEarly && !isTooLate;

          final bool canAttempt = isGpsReady && isWindowOpen;

          void onProceed() {
            if (!isInRange) {
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Anda berada di luar jangkauan, mohon coba lagi',
                    ),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              return;
            }
            context.push('${Routes.face}?type=checkin');
          }

          String? helperText;
          if (isTooLate) {
            helperText =
                'Presensi masuk ditutup pukul ${school.ontimeThreshold}. '
                'Anda dinyatakan terlambat hari ini.';
          } else if (isTooEarly) {
            helperText = 'Check-in opens at ${school.checkinStart}.';
          } else if (!isGpsReady) {
            helperText = 'Waiting for high-accuracy GPS signal...';
          } else if (!isInRange) {
            helperText =
                'Anda berada di luar jangkauan (${distanceMeters ?? '-'} m). '
                'Mohon mendekat ke sekolah untuk check-in.';
          }

          return Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Confirm Geofence Location',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  'Pastikan Anda berada dalam radius 1000 meter dari sekolah untuk dapat melakukan check-in.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: Card(
                    clipBehavior: Clip.antiAlias,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Stack(
                      children: [
                        MiniMap(
                          schoolLat: school.latitude,
                          schoolLng: school.longitude,
                          schoolName: school.name,
                          allowedRadiusM: school.allowedRadiusM,
                          userLat: locationAsync.valueOrNull?.lat,
                          userLng: locationAsync.valueOrNull?.lng,
                          height: double.infinity,
                        ),
                        Positioned(
                          left: 12,
                          top: 12,
                          right: 12,
                          child: Card(
                            color: Theme.of(
                              context,
                            ).colorScheme.surface.withValues(alpha: 0.90),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: GpsIndicator(
                                state: gpsState,
                                distanceMeters: distanceMeters,
                                allowedRadiusM: school.allowedRadiusM,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                PrimaryButton(
                  label: 'Proceed to Face Verification',
                  icon: Icons.face_outlined,
                  loading: false,
                  onPressed: canAttempt ? onProceed : null,
                  helper: helperText,
                ),
                const SizedBox(height: 12),
              ],
            ),
          );
        },
      ),
    );
  }

  static GpsState _stateFor(AsyncValue<GeoPoint> locationAsync) {
    if (locationAsync.hasError) return GpsState.denied;
    if (locationAsync.isLoading) return GpsState.acquiring;
    return GpsState.ready;
  }

  static int? _distance(School school, AsyncValue<GeoPoint> locationAsync) {
    final GeoPoint? p = locationAsync.valueOrNull;
    if (p == null) return null;
    final GeoPoint here = GeoPoint(lat: school.latitude, lng: school.longitude);
    return here.distanceTo(p).round();
  }

  static List<int> _hourMinute(
    String hhmm,
    int defaultHour,
    int defaultMinute,
  ) {
    final List<String> parts = hhmm.split(':');
    return <int>[
      int.tryParse(parts.first) ?? defaultHour,
      parts.length > 1
          ? int.tryParse(parts[1]) ?? defaultMinute
          : defaultMinute,
    ];
  }
}
