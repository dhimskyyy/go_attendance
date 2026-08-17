import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/error_retry.dart';
import '../providers/admin_providers.dart';
import '../widgets/admin_loading.dart';
import '../widgets/chart_panel.dart';

class AdminStatsScreen extends ConsumerWidget {
  const AdminStatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final year = DateTime.now().year;
    final stats = ref.watch(monthlyStatsProvider(year));
    return Scaffold(
      appBar: AppBar(title: const Text('Statistik')),
      body: stats.when(
        loading: AdminLoading.new,
        error: (error, _) => ErrorRetry(message: error.toString(), onRetry: () async => ref.invalidate(monthlyStatsProvider(year))),
        data: (data) => data.isEmpty
            ? const EmptyState(icon: Icons.bar_chart, message: 'Belum ada statistik bulanan.')
            : ListView(padding: const EdgeInsets.all(16), children: [
                ChartPanel(title: 'Tren kehadiran $year', child: MonthlyBarChart(stats: data)),
                const SizedBox(height: 16),
                ChartPanel(title: 'Distribusi status', child: StatusPieChart(stats: data)),
              ]),
      ),
    );
  }
}
