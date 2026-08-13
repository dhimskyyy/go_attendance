import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/enums.dart';
import '../../../../core/extensions/enum_ext.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/error_retry.dart';
import '../../../../shared/widgets/status_chip.dart';
import '../../data/providers/history_data_providers.dart';
import '../widgets/attendance_detail_widgets.dart';

class AttendanceDetailScreen extends ConsumerWidget {
  const AttendanceDetailScreen({required this.attendanceId, super.key});

  final String attendanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(_attendanceDetailProvider(attendanceId));

    return Scaffold(
      appBar: AppBar(title: const Text('Detail Presensi')),
      body: detailAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => ErrorRetry(
          message: error.toString(),
          onRetry: () async {
            ref.invalidate(_attendanceDetailProvider(attendanceId));
          },
        ),
        data: (item) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _InfoCard(title: 'Tanggal', value: _formatDate(item.date)),
            const SizedBox(height: 12),
            _InfoCard(
              title: 'Jam Masuk',
              value: item.checkInAt != null
                  ? _formatTime(item.checkInAt!)
                  : '-',
            ),
            const SizedBox(height: 12),
            _InfoCard(
              title: 'Jam Pulang',
              value: item.checkOutAt != null
                  ? _formatTime(item.checkOutAt!)
                  : '-',
            ),
            const SizedBox(height: 12),
            _InfoCard(
              title: 'Status',
              value: switch (item.status) {
                AttendanceStatus.present => 'Hadir',
                AttendanceStatus.late => 'Terlambat',
                AttendanceStatus.checkedOut => 'Pulang',
                AttendanceStatus.autoCheckout => 'Auto Pulang',
              },
            ),
            const SizedBox(height: 12),
            if (item.isLate)
              _InfoCard(
                title: 'Keterangan',
                value: 'Terlambat',
                color: Colors.orange,
              ),
            const SizedBox(height: 12),
            _InfoCard(
              title: 'Durasi Kerja',
              value: item.workingDurationMin != null
                  ? '${(item.workingDurationMin! / 60).floor()}h ${item.workingDurationMin! % 60}m'
                  : '-',
            ),
            const SizedBox(height: 12),
            _InfoCard(
              title: 'Jarak dari Sekolah',
              value: item.distanceM != null ? '${item.distanceM} m' : '-',
            ),
            const SizedBox(height: 24),
            if (item.checkInPhotoUrl != null) ...[
              Text(
                'Foto Masuk',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              PhotoViewer(url: item.checkInPhotoUrl!),
              const SizedBox(height: 24),
            ],
            if (item.checkOutPhotoUrl != null) ...[
              Text(
                'Foto Pulang',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              PhotoViewer(url: item.checkOutPhotoUrl!),
            ],
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    final months = [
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
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  String _formatTime(DateTime time) {
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.title, required this.value, this.color});

  final String title;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.labelSmall),
            const SizedBox(height: 8),
            Text(
              value,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: color,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final _attendanceDetailProvider = FutureProvider.family((
  ref,
  String attendanceId,
) async {
  final result = await ref
      .watch(historyRepositoryProvider)
      .getAttendanceDetail(attendanceId: attendanceId);

  return result.fold((failure) => throw failure, (item) => item);
});
