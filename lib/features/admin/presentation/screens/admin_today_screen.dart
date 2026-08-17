import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/enums.dart';
import '../../../../core/routing/routes.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/error_retry.dart';
import '../../../../shared/widgets/status_chip.dart';
import '../providers/admin_providers.dart';
import '../widgets/admin_loading.dart';

class AdminTodayScreen extends ConsumerStatefulWidget {
  const AdminTodayScreen({super.key});

  @override
  ConsumerState<AdminTodayScreen> createState() => _AdminTodayScreenState();
}

class _AdminTodayScreenState extends ConsumerState<AdminTodayScreen> {
  String _query = '';
  AttendanceStatus? _filter;

  @override
  Widget build(BuildContext context) {
    final rows = ref.watch(todayAttendanceAdminProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Presensi Hari Ini')),
      body: rows.when(
        loading: AdminLoading.new,
        error: (error, _) => ErrorRetry(message: error.toString(), onRetry: () async => ref.invalidate(todayAttendanceAdminProvider)),
        data: (data) {
          final visible = data.where((item) {
            final q = _query.toLowerCase();
            return (_filter == null || item.status == _filter) &&
                (q.isEmpty || item.teacherName.toLowerCase().contains(q) || (item.teacherNip ?? '').toLowerCase().contains(q));
          }).toList();
          return Column(children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                onChanged: (value) => setState(() => _query = value),
                decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Cari nama atau NIP'),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                ChoiceChip(label: const Text('Semua'), selected: _filter == null, onSelected: (_) => setState(() => _filter = null)),
                const SizedBox(width: 8),
                ...AttendanceStatus.values.map((status) => Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(label: Text(status.wire), selected: _filter == status, onSelected: (_) => setState(() => _filter = status)),
                )),
              ]),
            ),
            const SizedBox(height: 8),
            Expanded(child: visible.isEmpty
                ? const EmptyState(icon: Icons.event_busy, message: 'Tidak ada presensi yang cocok.')
                : ListView.builder(
                    itemCount: visible.length,
                    itemBuilder: (_, index) {
                      final item = visible[index];
                      return ListTile(
                        leading: CircleAvatar(backgroundImage: item.teacherAvatarUrl == null ? null : NetworkImage(item.teacherAvatarUrl!), child: item.teacherAvatarUrl == null ? const Icon(Icons.person) : null),
                        title: Text(item.teacherName),
                        subtitle: Text('${item.teacherNip ?? '-'} · ${item.distanceM ?? 0} m'),
                        trailing: StatusChip(status: item.status, processingStatus: item.processingStatus),
                        onTap: () => context.push(Routes.attendanceDetailFor(item.attendanceId)),
                      );
                    },
                  )),
          ]);
        },
      ),
    );
  }
}
