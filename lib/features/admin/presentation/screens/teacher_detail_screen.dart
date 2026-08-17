import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routing/routes.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/error_retry.dart';
import '../../../../shared/widgets/stat_card.dart';
import '../../../../shared/widgets/status_chip.dart';
import '../providers/admin_providers.dart';
import '../widgets/admin_loading.dart';

class TeacherDetailScreen extends ConsumerWidget {
  const TeacherDetailScreen({required this.id, super.key});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(teacherDetailProvider(id));
    return Scaffold(
      appBar: AppBar(title: const Text('Detail Guru')),
      body: detail.when(
        loading: AdminLoading.new,
        error: (error, _) => ErrorRetry(message: error.toString(), onRetry: () async => ref.invalidate(teacherDetailProvider(id))),
        data: (data) => ListView(padding: const EdgeInsets.all(16), children: [
          Row(children: [
            CircleAvatar(radius: 32, backgroundImage: data.avatarUrl == null ? null : NetworkImage(data.avatarUrl!), child: data.avatarUrl == null ? const Icon(Icons.person) : null),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(data.fullName, style: Theme.of(context).textTheme.titleLarge),
              Text('${data.nip ?? '-'} · ${data.position ?? '-'}'),
            ])),
          ]),
          const SizedBox(height: 16),
          GridView.count(crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), childAspectRatio: 1.8, children: [
            StatCard(label: 'Hadir', value: '${data.presentCount}'),
            StatCard(label: 'Telat', value: '${data.lateCount}'),
            StatCard(label: 'Auto', value: '${data.autoCheckoutCount}'),
            StatCard(label: 'Absen', value: '${data.absentCount}'),
          ]),
          const SizedBox(height: 16),
          Text('Riwayat', style: Theme.of(context).textTheme.titleMedium),
          if (data.recentHistory.isEmpty)
            const EmptyState(icon: Icons.history, message: 'Belum ada riwayat presensi.')
          else
            ...data.recentHistory.map((item) => ListTile(
              title: Text('${item.date.day}/${item.date.month}/${item.date.year}'),
              subtitle: Text(item.status.wire),
              trailing: StatusChip(status: item.status, processingStatus: item.processingStatus),
              onTap: () => context.push(Routes.attendanceDetailFor(item.id)),
            )),
        ]),
      ),
    );
  }
}
