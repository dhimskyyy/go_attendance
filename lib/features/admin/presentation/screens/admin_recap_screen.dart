import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/error_retry.dart';
import '../providers/admin_providers.dart';
import '../widgets/admin_loading.dart';

class AdminRecapScreen extends ConsumerStatefulWidget {
  const AdminRecapScreen({super.key});

  @override
  ConsumerState<AdminRecapScreen> createState() => _AdminRecapScreenState();
}

class _AdminRecapScreenState extends ConsumerState<AdminRecapScreen> {
  late DateTime _start;
  late DateTime _end;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _start = DateTime(now.year, now.month, 1);
    _end = DateTime(now.year, now.month + 1, 0);
  }

  Future<void> _pick() async {
    final DateTime now = DateTime.now();
    final DateTime firstDate = DateTime(2020);
    final DateTime lastDate = DateTime(
      now.year,
      now.month,
      now.day,
    ).add(const Duration(days: 1));
    DateTime start = _start;
    DateTime end = _end;
    if (end.isAfter(lastDate)) end = lastDate;
    if (start.isAfter(end)) start = end;
    if (start.isBefore(firstDate)) start = firstDate;
    final DateTimeRange? range = await showDateRangePicker(
      context: context,
      firstDate: firstDate,
      lastDate: lastDate,
      initialDateRange: DateTimeRange(start: start, end: end),
    );
    if (range != null) {
      setState(() {
        _start = range.start;
        _end = range.end;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final recap = ref.watch(recapProvider(RecapRange(start: _start, end: _end)));
    return Scaffold(
      appBar: AppBar(title: const Text('Rekapitulasi'), actions: [IconButton(onPressed: _pick, icon: const Icon(Icons.date_range))]),
      body: recap.when(
        loading: AdminLoading.new,
        error: (error, _) => ErrorRetry(message: error.toString(), onRetry: () async => ref.invalidate(recapProvider)),
        data: (rows) => rows.isEmpty
            ? const EmptyState(icon: Icons.table_chart_outlined, message: 'Tidak ada data rekap pada rentang ini.')
            : ListView.builder(
                itemCount: rows.length,
                itemBuilder: (_, i) {
                  final item = rows[i];
                  return ListTile(
                    title: Text(item.teacherName),
                    subtitle: Text('${item.teacherNip ?? '-'} · Hadir ${item.present} · Telat ${item.late} · Auto ${item.autoCheckout} · Absen ${item.absent}'),
                  );
                },
              ),
      ),
    );
  }
}
