import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_attendance/core/theme/app_theme.dart';
import 'package:go_attendance/features/admin/domain/entities/monthly_stat.dart';
import 'package:go_attendance/features/admin/presentation/widgets/chart_panel.dart';

void main() {
  Widget wrap(Widget child) => MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(body: SizedBox(height: 300, child: child)),
  );

  group('MonthlyBarChart', () {
    testWidgets('shows empty message when all months are zero', (tester) async {
      await tester.pumpWidget(
        wrap(
          MonthlyBarChart(stats: [
            MonthlyStat(
              month: DateTime(2026, 1, 1),
              present: 0,
              late: 0,
              autoCheckout: 0,
              absent: 0,
            ),
          ]),
        ),
      );
      expect(
        find.text('Belum ada data kehadiran pada tahun ini.'),
        findsOneWidget,
      );
    });

    testWidgets('renders bars when data exists', (tester) async {
      await tester.pumpWidget(
        wrap(
          MonthlyBarChart(stats: [
            MonthlyStat(
              month: DateTime(2026, 1, 1),
              present: 5,
              late: 2,
              autoCheckout: 1,
              absent: 0,
            ),
          ]),
        ),
      );
      expect(find.byType(BarChart), findsOneWidget);
    });
  });

  group('StatusPieChart', () {
    testWidgets('shows empty message when all statuses are zero', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(
          StatusPieChart(stats: [
            MonthlyStat(
              month: DateTime(2026, 1, 1),
              present: 0,
              late: 0,
              autoCheckout: 0,
              absent: 0,
            ),
          ]),
        ),
      );
      expect(find.text('Belum ada data status pada tahun ini.'), findsOneWidget);
    });

    testWidgets('renders sections only for non-zero statuses', (tester) async {
      await tester.pumpWidget(
        wrap(
          StatusPieChart(stats: [
            MonthlyStat(
              month: DateTime(2026, 1, 1),
              present: 10,
              late: 0,
              autoCheckout: 0,
              absent: 3,
            ),
          ]),
        ),
      );
      expect(find.byType(PieChart), findsOneWidget);
    });
  });
}