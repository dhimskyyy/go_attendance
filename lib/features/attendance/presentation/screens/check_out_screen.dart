import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/enums.dart';
import '../../../../core/routing/routes.dart';
import '../../../../core/utils/date_time_utils.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/error_retry.dart';
import '../../../../shared/widgets/primary_button.dart';
import '../../../home/domain/entities/school.dart';
import '../../../home/domain/entities/today_attendance.dart';
import '../../../home/presentation/providers/home_providers.dart';

class CheckOutScreen extends ConsumerWidget {
  const CheckOutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<TodayAttendance> todayAsync = ref.watch(
      todayAttendanceProvider,
    );
    final AsyncValue<School> schoolAsync = ref.watch(schoolProvider);
    final AsyncValue<DateTime> clockAsync = ref.watch(clockProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Presensi Pulang')),
      body: todayAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (Object e, StackTrace st) => ErrorRetry(
          message: e.toString(),
          onRetry: () async => ref.invalidate(todayAttendanceProvider),
        ),
        data: (TodayAttendance today) {
          if (!today.hasCheckedIn) {
            return const EmptyState(
              icon: Icons.event_busy_outlined,
              message: 'Anda belum melakukan presensi masuk hari ini.',
            );
          }

          if (today.status == AttendanceStatus.autoCheckout) {
            return const EmptyState(
              icon: Icons.bedtime_outlined,
              message:
                  'Presensi pulang sudah tercatat otomatis oleh sistem pada pukul 04:00.',
            );
          }

          if (today.hasCheckedOut) {
            return _SuccessView(today: today);
          }

          return schoolAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (Object e, StackTrace st) => ErrorRetry(
              message: e.toString(),
              onRetry: () async => ref.invalidate(schoolProvider),
            ),
            data: (School school) {
              final DateTime now = clockAsync.valueOrNull ?? DateTime.now();
              final int checkoutHour =
                  int.tryParse(school.checkoutStart.split(':').first) ?? 16;
              final bool isAllowed = DateTimeUtils.isCheckOutAllowed(
                now,
                school.timezone,
                startHour: checkoutHour,
              );
              final String? helper = isAllowed
                  ? null
                  : 'Tersedia mulai pukul ${school.checkoutStart}';

              return ListView(
                padding: const EdgeInsets.all(16),
                children: <Widget>[
                  _SummaryCard(today: today),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Text(
                            'Verifikasi pulang',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Lanjutkan ke verifikasi wajah untuk menyimpan presensi pulang.',
                          ),
                          const SizedBox(height: 16),
                          PrimaryButton(
                            label: 'Check-Out',
                            icon: Icons.logout,
                            helper: helper,
                            onPressed: isAllowed
                                ? () => context.push(
                                    '${Routes.face}?type=checkout',
                                  )
                                : null,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.today});

  final TodayAttendance today;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Ringkasan presensi masuk',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            _Row(label: 'Jam masuk', value: _formatTime(today.checkInAt)),
            _Row(label: 'Lokasi', value: '${today.distanceM ?? '-'} m'),
            _Row(label: 'Status', value: _statusText(today.status)),
          ],
        ),
      ),
    );
  }
}

class _SuccessView extends StatelessWidget {
  const _SuccessView({required this.today});

  final TodayAttendance today;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.check_circle, color: Colors.green, size: 56),
            const SizedBox(height: 16),
            Text(
              'Presensi Pulang Berhasil',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            Text('Jam pulang: ${_formatTime(today.checkOutAt)}'),
            const Text('Status: checked_out'),
            Text(
              'Durasi kerja: ${formatWorkingDuration(today.workingDurationMin)}',
            ),
            const SizedBox(height: 24),
            OutlinedButton(
              onPressed: () => context.go(Routes.home),
              child: const Text('Kembali ke Beranda'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: <Widget>[
          SizedBox(width: 96, child: Text(label)),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

String _formatTime(DateTime? dt) {
  if (dt == null) return '-';
  final DateTime local = dt.toLocal();
  return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}

String _statusText(AttendanceStatus status) => switch (status) {
  AttendanceStatus.present => 'Hadir',
  AttendanceStatus.late => 'Terlambat',
  AttendanceStatus.checkedOut => 'checked_out',
  AttendanceStatus.autoCheckout => 'auto_checkout',
};

String formatWorkingDuration(int? minutes) {
  if (minutes == null) return '-';
  final int hours = minutes ~/ 60;
  final int mins = minutes % 60;
  return '$hours jam $mins menit';
}
