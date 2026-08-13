import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routing/routes.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/error_retry.dart';
import '../../domain/value_objects/history_range.dart';
import '../providers/history_providers.dart';
import '../widgets/history_list_item.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  HistoryRangeType _currentRange = HistoryRangeType.daily;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(_onTabChanged);
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    super.dispose();
  }

  void _onTabChanged() {
    if (!_tabController.indexIsChanging) {
      setState(() {
        _currentRange = HistoryRangeType.values[_tabController.index];
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final range = HistoryRange(type: _currentRange, date: DateTime.now());

    final historyAsync = ref.watch(historyNotifierProvider(range));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat Presensi'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Harian'),
            Tab(text: 'Mingguan'),
            Tab(text: 'Bulanan'),
            Tab(text: 'Tahunan'),
          ],
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await ref.read(historyNotifierProvider(range).notifier).refresh();
        },
        child: historyAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stack) => ErrorRetry(
            message: error.toString(),
            onRetry: () async {
              await ref.read(historyNotifierProvider(range).notifier).refresh();
            },
          ),
          data: (state) {
            if (state.items.isEmpty) {
              return const EmptyState(
                icon: Icons.event_busy_outlined,
                message: 'Tidak ada riwayat presensi.',
              );
            }

            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: state.items.length + (state.hasMore ? 1 : 0),
              itemBuilder: (context, index) {
                if (index == state.items.length) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Center(
                      child: ElevatedButton(
                        onPressed: () {
                          ref
                              .read(historyNotifierProvider(range).notifier)
                              .loadMore();
                        },
                        child: const Text('Load More'),
                      ),
                    ),
                  );
                }
                final item = state.items[index];
                return HistoryListItem(
                  item: item,
                  onTap: () {
                    context.push(Routes.attendanceDetailFor(item.id));
                  },
                );
              },
            );
          },
        ),
      ),
    );
  }
}
