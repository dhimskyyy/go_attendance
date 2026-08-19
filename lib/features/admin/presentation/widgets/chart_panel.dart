import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../domain/entities/monthly_stat.dart';

class ChartPanel extends StatelessWidget {
  const ChartPanel({required this.title, required this.child, super.key});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 16),
            SizedBox(height: 220, child: child),
          ],
        ),
      ),
    );
  }
}

class MonthlyBarChart extends StatelessWidget {
  const MonthlyBarChart({required this.stats, super.key});

  final List<MonthlyStat> stats;

  @override
  Widget build(BuildContext context) {
    final List<MonthlyStat> months = stats.where((s) => s.total > 0).toList();
    if (months.isEmpty) {
      return const Center(
        child: Text('Belum ada data kehadiran pada tahun ini.'),
      );
    }
    return BarChart(
      BarChartData(
        borderData: FlBorderData(show: false),
        gridData: const FlGridData(show: false),
        titlesData: FlTitlesData(
          leftTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (double value, TitleMeta meta) {
                final int index = value.toInt() - 1;
                if (index < 0 || index >= months.length) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    '${months[index].month.month}',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                );
              },
            ),
          ),
        ),
        barGroups: [
          for (int i = 0; i < months.length; i++)
            BarChartGroupData(
              x: i + 1,
              barRods: [
                BarChartRodData(
                  toY: months[i].total.toDouble(),
                  color: Theme.of(context).colorScheme.primary,
                  width: 14,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(4),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class StatusPieChart extends StatelessWidget {
  const StatusPieChart({required this.stats, super.key});

  final List<MonthlyStat> stats;

  @override
  Widget build(BuildContext context) {
    final present = stats.fold<int>(0, (v, e) => v + e.present);
    final late = stats.fold<int>(0, (v, e) => v + e.late);
    final auto = stats.fold<int>(0, (v, e) => v + e.autoCheckout);
    final absent = stats.fold<int>(0, (v, e) => v + e.absent);

    final sections = <PieChartSectionData>[
      if (present > 0)
        PieChartSectionData(
          value: present.toDouble(),
          title: 'Hadir',
          color: Colors.green,
          radius: 60,
        ),
      if (late > 0)
        PieChartSectionData(
          value: late.toDouble(),
          title: 'Telat',
          color: Colors.orange,
          radius: 60,
        ),
      if (auto > 0)
        PieChartSectionData(
          value: auto.toDouble(),
          title: 'Auto',
          color: Colors.blueGrey,
          radius: 60,
        ),
      if (absent > 0)
        PieChartSectionData(
          value: absent.toDouble(),
          title: 'Absen',
          color: Colors.red,
          radius: 60,
        ),
    ];

    if (sections.isEmpty) {
      return const Center(
        child: Text('Belum ada data status pada tahun ini.'),
      );
    }

    return PieChart(
      PieChartData(
        sections: sections,
        centerSpaceRadius: 40,
        sectionsSpace: 2,
      ),
    );
  }
}
