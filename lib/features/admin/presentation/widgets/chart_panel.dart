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
    return BarChart(
      BarChartData(
        barGroups: [
          for (int i = 0; i < stats.length; i++)
            BarChartGroupData(
              x: i + 1,
              barRods: [
                BarChartRodData(
                  toY: stats[i].total.toDouble(),
                  color: Theme.of(context).colorScheme.primary,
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

    return PieChart(
      PieChartData(
        sections: [
          PieChartSectionData(value: present.toDouble(), title: 'Hadir'),
          PieChartSectionData(value: late.toDouble(), title: 'Telat'),
          PieChartSectionData(value: auto.toDouble(), title: 'Auto'),
          PieChartSectionData(value: absent.toDouble(), title: 'Absen'),
        ],
      ),
    );
  }
}
