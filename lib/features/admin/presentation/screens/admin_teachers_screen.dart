import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routing/routes.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/error_retry.dart';
import '../../domain/entities/admin_teacher.dart';
import '../providers/admin_providers.dart';
import '../widgets/admin_loading.dart';

class AdminTeachersScreen extends ConsumerStatefulWidget {
  const AdminTeachersScreen({super.key});

  @override
  ConsumerState<AdminTeachersScreen> createState() =>
      _AdminTeachersScreenState();
}

class _AdminTeachersScreenState extends ConsumerState<AdminTeachersScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(
      teacherListProvider(TeacherListQuery(searchQuery: _query)),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Direktori Guru')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Cari nama atau NIP',
              ),
              onSubmitted: (value) => setState(() => _query = value.trim()),
            ),
          ),
          Expanded(
            child: async.when(
              loading: AdminLoading.new,
              error: (error, _) => ErrorRetry(
                message: error.toString(),
                onRetry: () async => ref.invalidate(
                  teacherListProvider(TeacherListQuery(searchQuery: _query)),
                ),
              ),
              data: (page) {
                final List<AdminTeacher> items = page.$1;
                if (items.isEmpty) {
                  return const EmptyState(
                    icon: Icons.people_outline,
                    message: 'Belum ada guru terdaftar.',
                  );
                }
                return ListView.builder(
                  itemCount: items.length,
                  itemBuilder: (_, i) {
                    final AdminTeacher t = items[i];
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundImage: t.avatarUrl == null
                            ? null
                            : NetworkImage(t.avatarUrl!),
                        child: t.avatarUrl == null
                            ? const Icon(Icons.person)
                            : null,
                      ),
                      title: Text(t.fullName),
                      subtitle: Text('${t.nip ?? '-'} · ${t.position ?? '-'}'),
                      onTap: () =>
                          context.push(Routes.adminTeacherDetailFor(t.id)),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
