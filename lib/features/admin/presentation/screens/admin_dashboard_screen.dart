import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routing/routes.dart';
import '../../../../core/theme/spacing.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/error_retry.dart';
import '../../../../shared/widgets/stat_card.dart';
import '../providers/admin_providers.dart';
import '../widgets/admin_loading.dart';

class AdminDashboardScreen extends ConsumerWidget {
  const AdminDashboardScreen({super.key});

  Future<void> _showBroadcastDialog(BuildContext context, WidgetRef ref) async {
    final titleController = TextEditingController();
    final bodyController = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Kirim Pengumuman'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleController,
              maxLength: 80,
              decoration: const InputDecoration(
                labelText: 'Judul',
                hintText: 'Contoh: Rapat Guru',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: bodyController,
              maxLines: 4,
              maxLength: 500,
              decoration: const InputDecoration(
                labelText: 'Isi',
                hintText: 'Detail pengumuman…',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () async {
              final title = titleController.text.trim();
              final body = bodyController.text.trim();
              if (title.isEmpty) return;
              Navigator.of(dialogContext).pop();

              final failure = await ref
                  .read(broadcastAnnouncementNotifierProvider.notifier)
                  .send(title: title, body: body);

              if (!dialogContext.mounted && !context.mounted) return;
              if (context.mounted) {
                final messenger = ScaffoldMessenger.of(context);
                if (failure == null) {
                  messenger.showSnackBar(
                    const SnackBar(content: Text('Pengumuman berhasil dikirim')),
                  );
                } else {
                  messenger.showSnackBar(
                    SnackBar(content: Text(failure.message)),
                  );
                }
              }
            },
            child: const Text('Kirim'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(adminDashboardProvider);
    final broadcastState = ref.watch(broadcastAnnouncementNotifierProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard Admin'),
        actions: [
          if (broadcastState.inProgress)
            const Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            IconButton(
              onPressed: () => _showBroadcastDialog(context, ref),
              icon: const Icon(Icons.campaign_outlined),
              tooltip: 'Kirim pengumuman',
            ),
          IconButton(
            onPressed: () => context.push(Routes.adminStats),
            icon: const Icon(Icons.bar_chart_outlined),
            tooltip: 'Statistik',
          ),
        ],
      ),
      body: dashboard.when(
        loading: AdminLoading.new,
        error: (error, _) => ErrorRetry(
          message: error.toString(),
          onRetry: () async => ref.invalidate(adminDashboardProvider),
        ),
        data: (data) => RefreshIndicator(
          onRefresh: () async => ref.invalidate(adminDashboardProvider),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('Ringkasan hari ini', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: AppSpacing.md,
                crossAxisSpacing: AppSpacing.md,
                childAspectRatio: 1.6,
                children: [
                  StatCard(label: 'Hadir', value: '${data.presentToday}', icon: Icons.check_circle, tone: Colors.green),
                  StatCard(label: 'Terlambat', value: '${data.lateToday}', icon: Icons.schedule, tone: Colors.orange),
                  StatCard(label: 'Belum Masuk', value: '${data.absentToday}', icon: Icons.person_off, tone: Colors.red),
                  StatCard(label: 'Auto Check-Out', value: '${data.autoCheckoutToday}', icon: Icons.nightlight, tone: Colors.blueGrey),
                ],
              ),
              const SizedBox(height: 20),
              Text('Check-in terbaru', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              if (data.recentCheckIns.isEmpty)
                const SizedBox(height: 160, child: EmptyState(icon: Icons.event_busy, message: 'Belum ada check-in hari ini.'))
              else
                ...data.recentCheckIns.map((item) => ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.person)),
                  title: Text(item.teacherName),
                  subtitle: Text(item.teacherNip ?? '-'),
                  trailing: Text('${item.checkInAt.hour.toString().padLeft(2, '0')}:${item.checkInAt.minute.toString().padLeft(2, '0')}'),
                  onTap: () => context.push(Routes.attendanceDetailFor(item.attendanceId)),
                )),
            ],
          ),
        ),
      ),
    );
  }
}
